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
    expect(c.brands, hasLength(9));
    expect(
      c.products.map((p) => p['cut_type']).toSet(),
      containsAll(cuts.keys.where((key) => !['Regular', 'Boxy'].contains(key))),
    );
    final dates = c.products.map((p) => p['added_at']).toList();
    expect(
      dates,
      orderedEquals(dates.toList()..sort((a, b) => b.compareTo(a))),
    );
    for (final o in c.outfits) {
      for (final id in o['items']) {
        final p = c.item(id);
        final q = c.similar(p).first;
        expect(q['brand'], isNot(p['brand']));
        expect(q['in_stock'], isTrue);
        for (final key in ['category', 'cut_type', 'color']) {
          expect(q[key], p[key]);
        }
      }
    }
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
