import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mono_fashion/catalog.dart';
import 'package:mono_fashion/main.dart';
import 'package:mono_fashion/shop.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Catalog catalog;
  setUpAll(() async {
    catalog = await Catalog.load();
  });
  testWidgets('Kapak altından alternatif seçilip stüdyoya eklenir', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: shopTheme,
        home: Home(initialCatalog: catalog),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('ERKEK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kombin'));
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.byType(BackButton)).dx, lessThan(70));
    final cover = find.byKey(const ValueKey('outfit-0-0'));
    await tester.ensureVisible(cover);
    await tester.pumpAndSettle();
    await tester.tap(cover);
    await tester.pumpAndSettle();
    final swap = find.text('Değiştir').first;
    await tester.ensureVisible(swap);
    await tester.pumpAndSettle();
    await tester.tap(swap);
    await tester.pumpAndSettle();
    final next = catalog.outfits.first['options'][0][1];
    expect(
      find.descendant(
        of: cover,
        matching: find.text(catalog.item(next)['title']),
      ),
      findsOneWidget,
    );
    final add = find.text('Stüdyoya ekle').first;
    await tester.ensureVisible(add);
    await tester.pumpAndSettle();
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(
      (await SharedPreferences.getInstance()).getStringList('studio'),
      contains(next),
    );
    expect(find.text('Kombini Kaydet'), findsOneWidget);
    await tester.tap(find.text('Mağazalarda Gör (2)'));
    await tester.pumpAndSettle();
    expect(find.text('Mağazalarda Gör'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kombini Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('Kombini sil'), findsOneWidget);
  });
}
