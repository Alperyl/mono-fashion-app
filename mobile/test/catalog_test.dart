import 'package:flutter_test/flutter_test.dart';
import 'package:mono_fashion/catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Fiyat ve stok güncellemesi', () {
    expect(
      compareProduct(
        {'price': 800, 'in_stock': false},
        {'price': 750, 'in_stock': true},
      ),
      'Önceki fiyat: 800 ₺ • Tekrar stokta',
    );
  });
  test('Türkçe ve İngilizce kesim aramaları', () {
    for (final pair in [
      ['baggy', 'Geniş Paça'],
      ['Baggy', 'Bol Kesim'],
      ['half zip', 'Yarım Fermuarlı'],
      ['boxy', 'Kısa Geniş Kalıp'],
      ['kumaş pantolon', 'pileli pantolon'],
    ]) {
      expect(normalize(pair.first), normalize(pair.last));
    }
  });
  test('Yerel katalog, tarih sırası ve değiştirilebilir parçalar', () async {
    final c = await Catalog.load();
    expect(c.brand(9)['name'], 'VOIDTR');
    expect(c.products.any((p) => p['brand'] == 9), isTrue);
    expect(c.brands.map((b) => b['id']).toSet(),
        c.products.map((p) => p['brand']).toSet());
    for (final p in c.products) {
      expect(p['product_url'], startsWith('https://'));
      expect(p['image_url'], startsWith('https://'));
      expect(p['cut_type'], anyOf('', isIn(cuts.keys)));
    }
    final dates = c.products.map((p) => p['added_at']).toList();
    expect(
      dates,
      orderedEquals(dates.toList()..sort((a, b) => b.compareTo(a))),
    );
    expect(c.featured, isNotEmpty);
    expect(
      c.featured.every(
        (p) =>
            p['featured_source'] != null &&
            p['image_url'] != null &&
            p['in_stock'],
      ),
      isTrue,
    );
    expect(c.outfits.length, greaterThanOrEqualTo(8));
    for (final o in c.outfits) {
      for (int i = 0; i < 2; i++) {
        final ids = o['options'][i] as List;
        expect(ids.first, o['items'][i]);
        expect(ids.length, greaterThan(1));
        final cover = c.item(ids.first);
        for (final id in ids) {
          final q = c.item(id);
          expect(q['in_stock'], isTrue);
          expect(q['image_url'], startsWith('https://'));
          for (final k in ['category', 'fit', 'neckline', 'detail']) {
            expect(q[k], cover[k]);
          }
        }
      }
    }
  });
  test('Ürünsüz mağaza dizine ve vitrine girmez', () async {
    final c = await Catalog.load();
    final first = c.featured.first;
    final small = Catalog(c.brands, [first], []);
    expect(small.brands.single['id'], first['brand']);
    expect(small.featured, [first]);
    expect(Catalog(c.brands, [], []).brands, isEmpty);
  });
  test('Kalıp tercihi beden önerisini değiştirir', () {
    final p = {
      'sizes': ['XS', 'S', 'M', 'L', 'XL'],
      'cut_type': 'Straight',
    };
    expect(suggest(p, {'size_offset': 0}, 170, 72, 0), 'M');
    expect(suggest(p, {'size_offset': 0}, 170, 72, 2), 'L');
  });
}
