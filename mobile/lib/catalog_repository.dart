import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'catalog.dart';

final _digest = RegExp(r'^[a-f0-9]{64}$');

class _Manifest {
  final String hash;
  final int count, rawSize, compressedSize;
  _Manifest(this.hash, this.count, this.rawSize, this.compressedSize);

  factory _Manifest.parse(List<int> bytes) {
    final m = jsonDecode(utf8.decode(bytes));
    if (m is! Map ||
        m['sha256'] is! String ||
        !_digest.hasMatch(m['sha256']) ||
        m['json_file'] != 'products.json' ||
        m['gzip_file'] != 'products.json.gz' ||
        m['product_count'] is! int || m['product_count'] <= 0 ||
        m['json_size_bytes'] is! int || m['json_size_bytes'] <= 0 ||
        m['gzip_size_bytes'] is! int || m['gzip_size_bytes'] <= 0) {
      throw const FormatException('Geçersiz katalog manifesti');
    }
    return _Manifest(m['sha256'], m['product_count'], m['json_size_bytes'],
        m['gzip_size_bytes']);
  }
}

typedef _Snapshot = ({String hash, Catalog catalog});

/// A validated snapshot is shown immediately, then revalidated in the background.
class CatalogRepository {
  CatalogRepository(this.directory, {http.Client? client}) : _client = client;

  final String? directory;
  final http.Client? _client;
  String? _localHash;
  static const _base =
      'https://raw.githubusercontent.com/Alperyl/mono-fashion-app/main/data/';

  static Future<CatalogRepository> open() async {
    try {
      final root = await getApplicationSupportDirectory();
      return CatalogRepository('${root.path}/catalog-v1');
    } on Exception {
      // Storage failure must not prevent opening the bundled catalog.
      return CatalogRepository(null);
    }
  }

  Future<Catalog> initial({String? previousSignals}) async {
    final path = directory;
    if (path != null) {
      try {
        final saved = await _restore(path, previousSignals);
        _localHash = saved.hash;
        return saved.catalog;
      } on Object {
        // A missing, truncated or incompatible cache is never trusted.
        _localHash = null;
      }
    }
    return Catalog.load(previousSignals: previousSignals);
  }

  Future<Uint8List> _get(String name) async {
    final url = Uri.parse('$_base$name');
    const headers = {'Accept-Encoding': 'gzip'};
    final request = _client?.get(url, headers: headers) ??
        http.get(url, headers: headers);
    final response = await request.timeout(const Duration(seconds: 6));
    if (response.statusCode != 200) {
      throw HttpException('HTTP ${response.statusCode}', uri: url);
    }
    return response.bodyBytes;
  }

  /// null means the displayed, hash-verified cache is already current.
  Future<Catalog?> refresh({String? previousSignals}) async {
    _Manifest? manifest;
    try {
      manifest = _Manifest.parse(await _get('manifest.json'));
    } on TimeoutException {
      rethrow; // Keep the already displayed local snapshot.
    } on HttpException {
      // Older deployments only publish plain JSON.
    } on FormatException {
      // Treat an invalid manifest like a legacy feed.
    }
    if (manifest != null && manifest.hash == _localHash) return null;

    final sidecars = await Future.wait([_get('brands.json'), _get('outfits.json')]);
    Future<Catalog> fetch(bool compressed) async {
      final bytes = await _get(compressed ? 'products.json.gz' : 'products.json');
      final result = await _import(
        directory, manifest, previousSignals, compressed,
        [sidecars.first, bytes, sidecars.last].map(
          (b) => TransferableTypedData.fromList([b]),
        ).toList(),
      );
      _localHash = result.hash;
      return result.catalog;
    }

    if (manifest != null) {
      try {
        return await fetch(true);
      } on Object {
        // Even the plain fallback must match the advertised digest and count.
      }
    }
    return fetch(false);
  }

  // Static entry points keep clients, widgets and platform channels out of isolates.
  static Future<_Snapshot> _restore(String path, String? previous) =>
      Isolate.run(() {
        final meta = jsonDecode(File('$path/current.json').readAsStringSync());
        final String hash = meta['sha256'];
        if (!_digest.hasMatch(hash)) throw const FormatException();
        final packed = File('$path/$hash.json.gz').readAsBytesSync();
        final raw = gzip.decode(packed);
        if (sha256.convert(raw).toString() != hash) throw const FormatException();
        final catalog = Catalog.fromBytes([
          base64Decode(meta['brands']),
          raw,
          base64Decode(meta['outfits']),
        ], previous, false);
        return (hash: hash, catalog: catalog);
      }, debugName: 'KOLEKT restore');

  static Future<_Snapshot> _import(
    String? path,
    _Manifest? manifest,
    String? previous,
    bool compressed,
    List<TransferableTypedData> files,
  ) => Isolate.run(() {
    final parts = files.map((f) => f.materialize().asUint8List()).toList();
    final payload = parts[1];
    // Some HTTP clients already decode a Content-Encoding: gzip response.
    final zipped = compressed && payload.length >= 2 &&
        payload[0] == 0x1f && payload[1] == 0x8b;
    if (zipped && payload.length != manifest!.compressedSize) {
      throw const FormatException('Eksik gzip');
    }
    final raw = zipped ? gzip.decode(payload) : payload;
    final hash = sha256.convert(raw).toString();
    if (manifest != null &&
        (raw.length != manifest.rawSize || hash != manifest.hash)) {
      throw const FormatException('Katalog özeti eşleşmiyor');
    }
    final catalog = Catalog.fromBytes(
      [parts.first, raw, parts.last], previous, true,
      expectedCount: manifest?.count,
    );
    if (path != null) {
      try {
        _commit(path, hash, zipped ? payload : gzip.encode(raw),
            parts.first, parts.last);
      } on FileSystemException {
        // Valid online data remains usable even on a full disk.
      }
    }
    return (hash: hash, catalog: catalog);
  }, debugName: 'KOLEKT verify and install');

  static void _commit(String path, String hash, List<int> packed,
      Uint8List brands, Uint8List outfits) {
    final dir = Directory(path)..createSync(recursive: true);
    final productPath = '$path/$hash.json.gz';
    File('$productPath.tmp')
      ..writeAsBytesSync(packed, flush: true)
      ..renameSync(productPath);
    // This atomic rename switches products, brands and outfits together.
    File('$path/current.tmp')
      ..writeAsStringSync(jsonEncode({
        'sha256': hash,
        'brands': base64Encode(brands),
        'outfits': base64Encode(outfits),
      }), flush: true)
      ..renameSync('$path/current.json');
    for (final file in dir.listSync(followLinks: false).whereType<File>()) {
      if (file.path != productPath && file.path.endsWith('.json.gz')) {
        file.deleteSync();
      }
    }
  }
}
