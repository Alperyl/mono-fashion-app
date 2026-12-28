import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mono_fashion/catalog.dart';
import 'package:mono_fashion/kolekt_theme.dart';
import 'package:mono_fashion/main.dart';
import 'package:mono_fashion/theme_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Koyu varsayılan ve tüm görünüm seçimleri kalıcı', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final controller = ThemeController(prefs);
    expect(controller.value, ThemeMode.dark);
    for (final mode in ThemeMode.values) {
      await controller.select(mode);
      expect(ThemeController(prefs).value, mode);
      expect(prefs.getString(ThemeController.key), mode.name);
    }
    await prefs.setString(ThemeController.key, 'unknown');
    expect(ThemeController(prefs).value, ThemeMode.dark);
  });
  test('Matte & Lime ve Gallery Monochrome paletleri', () {
    for (final theme in [KolektTheme.dark(), KolektTheme.light()]) {
      final dark = theme.brightness == Brightness.dark;
      final c = theme.extension<KolektColors>()!;
      expect(
        [
          c.background,
          c.surface,
          c.sheetBackground,
          c.border,
          c.textPrimary,
          c.textSecondary,
          c.accent,
          c.onAccent,
          c.overlayBadgeBg,
          c.overlayBadgeFg,
          c.favoriteActive,
          c.shimmerBase,
          c.shimmerHighlight,
        ].map((v) => v.toARGB32()),
        dark
            ? [
                0xff0d0d0d,
                0xff1a1a1a,
                0xff141414,
                0xff262626,
                0xffffffff,
                0xff8e8e93,
                0xffd4ff00,
                0xff0d0d0d,
                0xa60d0d0d,
                0xffffffff,
                0xffd4ff00,
                0xff1a1a1a,
                0xff262626,
              ]
            : [
                0xffffffff,
                0xfff4f4f5,
                0xffffffff,
                0xffe4e4e7,
                0xff0a0a0a,
                0xff71717a,
                0xff0a0a0a,
                0xffffffff,
                0xe0ffffff,
                0xff0a0a0a,
                0xff0a0a0a,
                0xfff4f4f5,
                0xffe4e4e7,
              ],
      );
      expect(theme.scaffoldBackgroundColor, c.background);
      expect(theme.sliderTheme.activeTrackColor, c.accent);
      expect(theme.bottomSheetTheme.modalBackgroundColor, c.sheetBackground);
      final bars = KolektTheme.bars(theme.brightness);
      expect(
        bars.statusBarIconBrightness,
        dark ? Brightness.light : Brightness.dark,
      );
      expect(
        bars.systemNavigationBarIconBrightness,
        bars.statusBarIconBrightness,
      );
    }
  });
  late Catalog catalog;
  setUpAll(() async {
    catalog = await Catalog.load();
  });
  testWidgets('Profil açıkken görünüm değişimi konumu ve sayfayı korur', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({'defaultGender': 'Erkek'});
    final controller = ThemeController(await SharedPreferences.getInstance());
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(Kolekt(controller: controller, initialCatalog: catalog));
    await t.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    await t.tap(find.byTooltip('Profil'));
    await t.pumpAndSettle();
    await t.drag(find.byType(ListView).last, const Offset(0, -500));
    await t.pumpAndSettle();
    final light = find.text('Açık');
    final pos = t.getCenter(light);
    await t.tap(light);
    await t.pumpAndSettle();
    expect(t.getCenter(light), pos);
    expect(
      t.element(light).kolektColors.background,
      KolektColors.light.background,
    );
    expect(controller.value, ThemeMode.light);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(
      t.element(find.text('KOLEKT')).kolektColors.accent,
      KolektColors.light.accent,
    );
    await t.tap(find.byTooltip('Kategoriler'));
    await t.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
  });
}
