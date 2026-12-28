import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;

@immutable
class KolektColors extends ThemeExtension<KolektColors> {
  const KolektColors({
    required this.background,
    required this.surface,
    required this.sheetBackground,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.accent,
    required this.onAccent,
    required this.overlayBadgeBg,
    required this.overlayBadgeFg,
    required this.favoriteActive,
    required this.shimmerBase,
    required this.shimmerHighlight,
  });
  final Color background;
  final Color surface;
  final Color sheetBackground;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color accent;
  final Color onAccent;
  final Color overlayBadgeBg;
  final Color overlayBadgeFg;
  final Color favoriteActive;
  final Color shimmerBase;
  final Color shimmerHighlight;
  static const dark = KolektColors(
    background: Color(0xff0d0d0d),
    surface: Color(0xff1a1a1a),
    sheetBackground: Color(0xff141414),
    border: Color(0xff262626),
    textPrimary: Color(0xffffffff),
    textSecondary: Color(0xff8e8e93),
    accent: Color(0xffd4ff00),
    onAccent: Color(0xff0d0d0d),
    overlayBadgeBg: Color(0xa60d0d0d),
    overlayBadgeFg: Color(0xffffffff),
    favoriteActive: Color(0xffd4ff00),
    shimmerBase: Color(0xff1a1a1a),
    shimmerHighlight: Color(0xff262626),
  );
  static const light = KolektColors(
    background: Color(0xffffffff),
    surface: Color(0xfff4f4f5),
    sheetBackground: Color(0xffffffff),
    border: Color(0xffe4e4e7),
    textPrimary: Color(0xff0a0a0a),
    textSecondary: Color(0xff71717a),
    accent: Color(0xff0a0a0a),
    onAccent: Color(0xffffffff),
    overlayBadgeBg: Color(0xe0ffffff),
    overlayBadgeFg: Color(0xff0a0a0a),
    favoriteActive: Color(0xff0a0a0a),
    shimmerBase: Color(0xfff4f4f5),
    shimmerHighlight: Color(0xffe4e4e7),
  );

  @override
  KolektColors copyWith({
    Color? background,
    Color? surface,
    Color? sheetBackground,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
    Color? accent,
    Color? onAccent,
    Color? overlayBadgeBg,
    Color? overlayBadgeFg,
    Color? favoriteActive,
    Color? shimmerBase,
    Color? shimmerHighlight,
  }) => KolektColors(
    background: background ?? this.background,
    surface: surface ?? this.surface,
    sheetBackground: sheetBackground ?? this.sheetBackground,
    border: border ?? this.border,
    textPrimary: textPrimary ?? this.textPrimary,
    textSecondary: textSecondary ?? this.textSecondary,
    accent: accent ?? this.accent,
    onAccent: onAccent ?? this.onAccent,
    overlayBadgeBg: overlayBadgeBg ?? this.overlayBadgeBg,
    overlayBadgeFg: overlayBadgeFg ?? this.overlayBadgeFg,
    favoriteActive: favoriteActive ?? this.favoriteActive,
    shimmerBase: shimmerBase ?? this.shimmerBase,
    shimmerHighlight: shimmerHighlight ?? this.shimmerHighlight,
  );
  @override
  KolektColors lerp(covariant KolektColors? other, double t) {
    if (other == null || identical(this, other)) return this;
    return KolektColors(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      sheetBackground: Color.lerp(sheetBackground, other.sheetBackground, t)!,
      border: Color.lerp(border, other.border, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      overlayBadgeBg: Color.lerp(overlayBadgeBg, other.overlayBadgeBg, t)!,
      overlayBadgeFg: Color.lerp(overlayBadgeFg, other.overlayBadgeFg, t)!,
      favoriteActive: Color.lerp(favoriteActive, other.favoriteActive, t)!,
      shimmerBase: Color.lerp(shimmerBase, other.shimmerBase, t)!,
      shimmerHighlight: Color.lerp(
        shimmerHighlight,
        other.shimmerHighlight,
        t,
      )!,
    );
  }

  BorderSide get outline => BorderSide(color: border);
  OutlineInputBorder get searchBorder =>
      OutlineInputBorder(borderRadius: round, borderSide: outline);
  RoundedRectangleBorder get tileShape =>
      RoundedRectangleBorder(borderRadius: round, side: outline);
  TextStyle get wordmark => photoWordmark.copyWith(color: textPrimary);
  TextStyle get brandStyle => const TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    letterSpacing: .8,
  ).copyWith(color: textSecondary);
  TextStyle get priceStyle =>
      TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: textPrimary);
}

extension KolektContext on BuildContext {
  KolektColors get kolektColors =>
      Theme.of(this).extension<KolektColors>() ??
      (isGallery ? KolektColors.light : KolektColors.dark);
  bool get isGallery => Theme.of(this).brightness == Brightness.light;
  Color get logoBackground =>
      isGallery ? kolektColors.surface : kolektColors.textPrimary;
  BorderSide? get badgeEdge => isGallery ? kolektColors.outline : null;
}

const seam = Color(0xccffffff);
const round = BorderRadius.all(Radius.circular(10));
const gap = SizedBox(height: 14);
const gutter = EdgeInsets.symmetric(horizontal: 16);
const photoWordmark = TextStyle(
  fontSize: 22,
  letterSpacing: 1.8,
  fontWeight: FontWeight.w800,
  color: Colors.white,
  height: 1.1,
);

const buttonStyle = TextStyle(
  fontSize: 14,
  fontWeight: FontWeight.w800,
  letterSpacing: .2,
);

String caps(String text) => text.replaceAll('i', 'İ').toUpperCase();

ThemeData get shopTheme => KolektTheme.dark();

abstract final class KolektTheme {
  static ThemeData light() => _build(KolektColors.light, Brightness.light);
  static ThemeData dark() => _build(KolektColors.dark, Brightness.dark);
  static SystemUiOverlayStyle bars(Brightness brightness) {
    final icons = brightness == Brightness.light
        ? Brightness.dark
        : Brightness.light;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarBrightness: brightness,
      statusBarIconBrightness: icons,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: icons,
    );
  }

  static ThemeData _build(KolektColors c, Brightness brightness) {
    final scheme = brightness == Brightness.light
        ? const ColorScheme.light()
        : const ColorScheme.dark();
    return ThemeData(
      extensions: [c],
      appBarTheme: AppBarThemeData(systemOverlayStyle: bars(brightness)),
      fontFamily: 'Manrope',
      brightness: brightness,
      scaffoldBackgroundColor: c.background,
      canvasColor: c.background,
      cardColor: c.surface,
      colorScheme: scheme.copyWith(
        primary: c.textPrimary,
        onPrimary: c.background,
        surface: c.background,
        onSurface: c.textPrimary,
        surfaceContainer: c.sheetBackground,
        surfaceContainerHighest: c.surface,
        onSurfaceVariant: c.textSecondary,
        outline: c.border,
        outlineVariant: c.border,
        secondary: c.textPrimary,
        secondaryContainer: c.surface,
        onSecondaryContainer: c.textPrimary,
        surfaceTint: Colors.transparent,
      ),
      dividerColor: c.border,
      dividerTheme: DividerThemeData(color: c.border, thickness: 1, space: 1),
      iconTheme: IconThemeData(color: c.textPrimary),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.sheetBackground,
        modalBackgroundColor: c.sheetBackground,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: c.accent,
        inactiveTrackColor: c.border,
        thumbColor: c.accent,
        overlayColor: c.accent.withAlpha(0x22),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.accent,
          foregroundColor: c.onAccent,
          textStyle: buttonStyle,
          minimumSize: const Size(64, 48),
          shape: const RoundedRectangleBorder(borderRadius: round),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: c.textPrimary),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: c.surface,
          foregroundColor: c.textPrimary,
          side: c.outline,
          minimumSize: const Size(64, 48),
          shape: const RoundedRectangleBorder(borderRadius: round),
        ),
      ),
    );
  }
}

// Product pigments and lighting are independent of the interface brightness.
abstract final class GarmentPaint {
  static const highlight = Colors.white;
  static const shade = Colors.black;
  static const shadow = Colors.black54;
  static const darkSeam = Colors.black26;
  static const lightSeam = Colors.white38;
}
