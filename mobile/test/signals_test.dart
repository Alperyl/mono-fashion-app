import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mono_fashion/catalog_signals.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Fiyat ve stok göstergeleri ilk kayıtta boş, düşüşte etkin, artışta temiz',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      CatalogSignals observe(
        int price,
        List<String> sizes, {
        bool fresh = true,
      }) => CatalogSignals()
        ..compare(prefs, [
          {'id': 'one', 'price': price, 'sizes': sizes, 'in_stock': true},
        ], fresh: fresh);
      final first = observe(150, ['M', 'L'], fresh: false);
      expect(first.discounts, isEmpty);
      expect(first.fewerSizes, isEmpty);
      final drop = observe(120, ['M']);
      expect(drop.discounts, contains('one'));
      expect(drop.fewerSizes, contains('one'));
      expect(observe(120, ['M']).discounts, contains('one'));
      final rise = observe(150, ['M', 'L']);
      expect(rise.discounts, isEmpty);
      expect(rise.fewerSizes, isEmpty);
    },
  );
}
