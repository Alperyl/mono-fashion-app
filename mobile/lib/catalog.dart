import 'dart:convert';
import 'dart:isolate';
import 'catalog_signals.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

typedef RowData = Map<String, dynamic>;
const cuts = {
  'Straight': 'Düz paça',
  'Bootcut': 'Çizme paça',
  'Flared': 'İspanyol paça',
  'Balloon': 'Balon paça',
  'Baggy': 'Bol kesim',
  'Super Baggy': 'Çok bol kesim',
  'Cropped Boxy': 'Kısa geniş kalıp',
  'Oversize': 'Bol kalıp',
  'Relaxed': 'Rahat kesim',
  'Regular': 'Standart kesim',
  'Boxy': 'Geniş kare kalıp',
};
const fits = ['Tam Oturan', 'Rahat', 'Ekstra Bol'];
const colors = {
  'Beyaz': 0xffeeeeee,
  'Bej': 0xffdac7a4,
  'Gri': 0xff8e9093,
  'Kahverengi': 0xff77482a,
  'Kırmızı': 0xffdc3434,
  'Yeşil': 0xff24874c,
  'Sarı': 0xfffeda35,
  'Turuncu': 0xffff8844,
  'Pembe': 0xffffabd2,
  'Mor': 0xff9655bf,
  'Antrasit': 0xff41434a,
  'Lacivert': 0xff203455,
  'Siyah': 0xff202024,
  'Haki': 0xff65694c,
  'Mavi': 0xff58779b,
  'Ekru': 0xfffaf3dd,
  'Bordo': 0xff732c3c,
};
final _separators = RegExp(r'[- ]+');

String normalize(String s) {
  s = s
      .replaceAll('İ', 'i')
      .toLowerCase()
      .replaceAll('ı', 'i')
      .replaceAll('ş', 's')
      .replaceAll('ç', 'c')
      .replaceAll('ğ', 'g')
      .replaceAll('ü', 'u')
      .replaceAll('ö', 'o')
      .replaceAll(_separators, ' ')
      .trim();
  for (final group in const [
    ['super baggy', 'cok bol kesim', 'cok bol'],
    ['baggy', 'genis paca', 'bol kesim'],
    ['half zip', 'yarim fermuarli'],
    ['boxy', 'kisa genis kalip'],
    ['kumas pantolon', 'pileli pantolon'],
  ]) {
    for (final alias in group.skip(1)) {
      s = s.replaceAll(alias, group.first);
    }
  }
  return s;
}

String _searchText(RowData p, String name) => normalize(
    "$name ${p['title']} ${p['category']} ${p['cut_type']} ${cuts[p['cut_type']] ?? ''} ${p['color']} ${p['fabric']} ${p['gsm']} GSM",
  );

bool matches(RowData p, String name, String query) {
  final text = _searchText(p, name);
  return normalize(query).split(' ').every(text.contains);
}

String suggest(
  RowData product,
  RowData brand,
  double height,
  double weight,
  int fit,
) {
  final sizes = product['sizes'] as List;
  if (sizes.length == 1) return sizes.first;
  final ease =
      const {
        'Oversize': 6,
        'Super Baggy': 6,
        'Baggy': 4,
        'Relaxed': 3,
        'Cropped Boxy': 2,
      }[product['cut_type']] ??
      0;
  final index =
      ((weight + (height - 170) * 0.35 + brand['size_offset'] - ease - 52) /
                  10 +
              fit * 0.65)
          .round();
  return sizes[index.clamp(0, sizes.length - 1)];
}

String compareProduct(RowData old, RowData current) {
  return [
    if (old['price'] != current['price']) "Önceki fiyat: ${old['price']} ₺",
    if (old['in_stock'] != current['in_stock'])
      current['in_stock'] ? 'Tekrar stokta' : 'Stok tükendi',
  ].join(' • ');
}

class Catalog {
  final List<RowData> brands, products, outfits;
  Catalog(List<RowData> stores, this.products, this.outfits)
      : brands = _activeStores(stores, products);

  static List<RowData> _activeStores(List<RowData> stores, List<RowData> rows) {
    final ids = rows.map((p) => p['brand']).toSet();
    return stores.where((b) => ids.contains(b['id'])).toList();
  }

  final signals = CatalogSignals();
  late final _byBrand = {for (final b in brands) b['id']: b};
  late final _byId = {for (final p in products) p['id']: p};
  late final List<String> searchIndex = [
    for (final p in products) _searchText(p, brand(p['brand'])['name']),
  ];
  late final List<RowData> featured = _featured();

  List<RowData> search(String query) {
    final terms = normalize(query).split(' ');
    final index = searchIndex;
    return [
      for (var i = 0; i < index.length; i++)
        if (terms.every(index[i].contains)) products[i],
    ];
  }

  List<RowData> _featured() {
    final groups = <int, List<RowData>>{};
    for (final p in products) {
      if (p['in_stock'] != true ||
          p['product_url'] == null ||
          p['image_url'] == null ||
          !const {
            'New Drop',
            'Yeni sezon',
            'Popüler',
          }.contains(p['featured_kind']) ||
          p['featured_source'] == null)
        continue;
      final source = Uri.tryParse(p['featured_source']);
      if (source == null ||
          source.scheme != 'https' ||
          source.pathSegments.where((s) => s.isNotEmpty).isEmpty ||
          source.host != Uri.parse(brand(p['brand'])['url']).host)
        continue;
      (groups[p['brand']] ??= []).add(p);
    }
    return [
      for (int i = 0; groups.values.any((g) => g.length > i); i++)
        for (final g in groups.values)
          if (g.length > i) g[i],
    ];
  }

  RowData brand(dynamic id) => _byBrand[id] ?? (throw const FormatException());
  RowData? findItem(String id) => _byId[id];
  RowData item(String id) => findItem(id) ?? (throw const FormatException());
  List<RowData> similar(RowData p) => products
      .where(
        (q) =>
            q['brand'] != p['brand'] &&
            q['in_stock'] == true &&
            ['category', 'color', 'cut_type'].every((k) => q[k] == p[k]),
      )
      .toList();

  static Future<Catalog> load({
    bool online = false,
    String? previousSignals,
  }) async {
    Future<TransferableTypedData> read(String name) async {
      if (!online) {
        final data = await rootBundle.load('assets/$name.json');
        return TransferableTypedData.fromList([data]);
      }
      final response = await http
          .get(Uri.parse(
            'https://raw.githubusercontent.com/Alperyl/mono-fashion-app/main/data/$name.json',
          ))
          .timeout(const Duration(seconds: 6));
      if (response.statusCode != 200) throw const FormatException();
      return TransferableTypedData.fromList([response.bodyBytes]);
    }

    final files = await Future.wait(
      ['brands', 'products', 'outfits'].map(read),
    );
    return Isolate.run(
      () => _parse(files, previousSignals, online),
      debugName: 'KOLEKT catalog',
    );
  }

  static Catalog _parse(
    List<TransferableTypedData> files,
    String? previousSignals,
    bool online,
  ) {
    final lists = files.map((file) {
      final body = utf8.decode(file.materialize().asUint8List());
      final rows = (jsonDecode(body) as List).cast<RowData>().toList();
      if (rows.isEmpty) throw const FormatException();
      return rows;
    }).toList();
    final products = lists[1].where((p) =>
        p['product_url'] != null && p['image_url'] != null).toList();
    if (products.isEmpty) throw const FormatException();
    final c = Catalog(lists[0], products, lists[2]);
    for (final b in c.brands) {
      if (b['id'] is! int ||
          b['name'] is! String ||
          b['size_offset'] is! num ||
          Uri.parse(b['url']).scheme != 'https')
        throw const FormatException();
    }
    for (final p in c.products) {
      c.brand(p['brand']);
      if (p['id'] is! String ||
          p['price'] is! num ||
          (p['gsm'] != null && p['gsm'] is! num) ||
          p['in_stock'] is! bool ||
          (p['sizes'] as List).cast<String>().toList().isEmpty ||
          [
            'title',
            'color',
            'category',
            'gender',
            'department',
            'fabric',
            'cut_type',
            'added_at',
          ].any((k) => p[k] is! String) ||
          [
            'product_url',
            'image_url',
          ].any((key) => Uri.parse(p[key]).scheme != 'https'))
        throw const FormatException();
    }
    for (final o in c.outfits) {
      if (o['title'] is! String ||
          o['note'] is! String ||
          (o['items'] as List).isEmpty)
        throw const FormatException();
      if (o['items'].length != 2 || (o['options'] as List).length != 2)
        throw const FormatException();
      for (int i = 0; i < 2; i++) {
        final ids = List<String>.from(o['options'][i]);
        if (ids.length < 2 || ids.first != o['items'][i])
          throw const FormatException();
        for (final id in ids) {
          final product = c.item(id);
          if (product['product_url'] == null ||
              product['image_url'] == null ||
              product['in_stock'] != true)
            throw const FormatException();
        }
      }
    }
    final hosts = {
      ...c.brands.map((b) => Uri.parse(b['url']).host),
      'flawwears.com',
      'www.flawwears.com',
      'manchcollection.com',
      'www.manchcollection.com',
    };
    for (final p in c.products) {
      if (!hosts.contains(Uri.parse(p['product_url']).host)) {
        throw const FormatException();
      }
    }
    c.products.sort((a, b) => b['added_at'].compareTo(a['added_at']));
    // Warm both indices after sorting, before returning to the UI isolate.
    c.searchIndex;
    c.featured;
    c.signals.evaluate(previousSignals, c.products, fresh: online);
    return c;
  }
}
