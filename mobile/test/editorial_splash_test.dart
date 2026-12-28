import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mono_fashion/kolekt_theme.dart';
import 'package:mono_fashion/widgets/editorial_splash_overlay.dart';

void main() {
  Widget app({bool ready = true, bool light = false}) => MaterialApp(
    theme: light ? KolektTheme.light() : KolektTheme.dark(),
    themeAnimationDuration: Duration.zero,
    home: EditorialLaunch(ready: ready, child: const SizedBox.expand()),
  );
  testWidgets('Logo maskesi, bekleme ve perde tek sefer oynar', (t) async {
    await t.pumpWidget(app());
    final overlay = find.byType(EditorialSplashOverlay);
    final logo = find.text('KOLEKT');
    final start = t.getCenter(logo).dy;
    await t.pump(const Duration(milliseconds: 560));
    final hold = t.getCenter(logo).dy;
    expect(hold, lessThan(start));
    await t.pump(const Duration(milliseconds: 200));
    expect(t.getCenter(logo).dy, closeTo(hold, .01));
    await t.pump(const Duration(milliseconds: 300));
    expect(t.getCenter(logo).dy, lessThan(hold));
    await t.pump(const Duration(milliseconds: 250));
    expect(overlay, findsNothing);
    await t.pumpWidget(app(light: true));
    expect(overlay, findsNothing);
  });

  testWidgets('Yavaş yerel yüklemede logo bekler ve açık paleti kullanır', (
    t,
  ) async {
    await t.pumpWidget(app(ready: false, light: true));
    await t.pump(const Duration(milliseconds: 1100));
    expect(
      t.widget<Text>(find.text('KOLEKT')).style!.color,
      KolektColors.light.textPrimary,
    );
    await t.pumpWidget(app(light: true));
    await t.pumpAndSettle();
    expect(find.byType(EditorialSplashOverlay), findsNothing);
  });
}
