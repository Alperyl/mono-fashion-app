import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mono_fashion/catalog_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late List<String> requests;
  late Map<String, List<int>> files;
  late CatalogRepository repo;
  bool timeout = false;
  List<int> encode(Object value) => utf8.encode(jsonEncode(value));

  void feed(int price) {
    final raw = encode([
      for (final id in ['a', 'b'])
        {
          'id': id, 'title': 'Tişört', 'brand': 11, 'price': price,
          'in_stock': true, 'category': 'Tişört', 'department': 'Üst Giyim',
          'gender': 'Unisex', 'sizes': ['M'], 'fabric': 'Pamuk',
          'cut_type': 'Regular', 'color': 'Gri', 'added_at': '2026-01-01',
          'product_url': 'https://store.example/$id',
          'image_url': 'https://store.example/$id.jpg',
        },
    ]);
    final zipped = gzip.encode(raw);
    files = {
      'brands.json': encode([
        {'id': 11, 'name': 'Store', 'url': 'https://store.example', 'size_offset': 0},
      ]),
      'products.json': raw,
      'products.json.gz': zipped,
      'outfits.json': encode([
        {
          'title': 'Test', 'note': '', 'items': ['a', 'b'],
          'options': [['a', 'b'], ['b', 'a']],
        }
      ]),
      'manifest.json': encode({
        'sha256': sha256.convert(raw).toString(),
        'product_count': 2, 'json_size_bytes': raw.length,
        'gzip_size_bytes': zipped.length,
        'json_file': 'products.json', 'gzip_file': 'products.json.gz',
      }),
    };
  }

  CatalogRepository start() => CatalogRepository(
    dir.path,
    client: MockClient((request) async {
      expect(request.headers['Accept-Encoding'], 'gzip');
      final file = request.url.pathSegments.last;
      requests.add(file);
      if (timeout) throw TimeoutException('Offline');
      final bytes = files[file];
      return bytes == null
          ? http.Response('', 404)
          : http.Response.bytes(bytes, 200);
    }),
  );

  setUp(() {
    dir = Directory.systemTemp.createTempSync('kolekt-cache-');
    timeout = false;
    requests = [];
    feed(100);
    repo = start();
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('Fresh gzip is verified, stored, and reused without data requests', () async {
    final first = await repo.refresh();
    expect(first!.item('a')['price'], 100);
    expect(requests, contains('products.json.gz'));
    expect(requests, isNot(contains('products.json')));
    requests.clear();
    final reopened = start();
    expect((await reopened.initial()).search('tisort'), hasLength(2));
    expect(await reopened.refresh(), isNull);
    expect(requests, ['manifest.json']);
    feed(80);
    expect((await reopened.refresh())!.item('a')['price'], 80);
    expect((await start().initial()).item('a')['price'], 80);
  });

  test('Missing manifest, missing gzip and damaged gzip use plain JSON', () async {
    for (final name in ['manifest.json', 'products.json.gz', 'corrupt']) {
      feed(90);
      requests.clear();
      if (name == 'corrupt') {
        files['products.json.gz']![0] = 0;
      } else {
        files.remove(name);
      }
      expect((await start().refresh())!.products, hasLength(2));
      expect(requests, contains('products.json'));
    }
  });

  test('Rejected update and manifest timeout preserve the verified cache', () async {
    await repo.refresh();
    feed(70);
    files['products.json'] = encode([]);
    files['products.json.gz'] = [31, 139];
    await expectLater(repo.refresh(), throwsFormatException);
    expect((await start().initial()).item('a')['price'], 100);
    feed(60);
    files['outfits.json'] = encode([]);
    await expectLater(repo.refresh(), throwsFormatException);
    timeout = true;
    requests.clear();
    await expectLater(repo.refresh(), throwsA(isA<TimeoutException>()));
    expect(requests, ['manifest.json']);
    expect((await start().initial()).item('a')['price'], 100);
  });

  test('Corrupt on-disk data falls back to assets and gets repaired', () async {
    await repo.refresh();
    dir.listSync().whereType<File>().firstWhere(
      (f) => f.path.endsWith('.gz'),
    ).writeAsBytesSync([0]);
    final reopened = start();
    expect((await reopened.initial()).products.length, greaterThan(2));
    expect((await reopened.refresh())!.products, hasLength(2));
    expect((await start().initial()).products, hasLength(2));
  });
}
