import 'package:material_ui/material_ui.dart';

const canvas = Color(0xff0d0d0d);
const mist = Color(0xff1a1a1a);
const panel = Color(0xff141414);
const line = Color(0xff262626);
const ink = Color(0xffffffff);
const muted = Color(0xff8e8e93);
const lime = Color(0xffd4ff00);
const glass = Color(0xa60d0d0d);
const seam = Color(0xccffffff);
const outline = BorderSide(color: line);
const round = BorderRadius.all(Radius.circular(10));
const gap = SizedBox(height: 14);
const gutter = EdgeInsets.symmetric(horizontal: 16);
const wordmark = TextStyle(
  fontSize: 22,
  letterSpacing: 1.8,
  fontWeight: FontWeight.w800,
  color: ink,
  height: 1.1,
);
const brandStyle = TextStyle(
  fontSize: 11,
  fontWeight: FontWeight.w600,
  letterSpacing: .8,
  color: muted,
);
const priceStyle = TextStyle(
  fontSize: 15,
  fontWeight: FontWeight.w700,
  color: ink,
);
const buttonStyle = TextStyle(
  fontSize: 14,
  fontWeight: FontWeight.w800,
  letterSpacing: .2,
);
const searchBorder = OutlineInputBorder(
  borderRadius: round,
  borderSide: outline,
);
const tileShape = RoundedRectangleBorder(borderRadius: round, side: outline);

String caps(String text) => text.replaceAll('i', 'İ').toUpperCase();

ThemeData get shopTheme => ThemeData(
  fontFamily: 'Manrope',
  brightness: Brightness.dark,
  scaffoldBackgroundColor: canvas,
  canvasColor: canvas,
  cardColor: mist,
  colorScheme: const ColorScheme.dark(
    primary: ink,
    onPrimary: canvas,
    surface: canvas,
    onSurface: ink,
    surfaceContainer: panel,
    surfaceContainerHighest: mist,
    onSurfaceVariant: muted,
    outline: line,
    outlineVariant: line,
    secondary: ink,
    secondaryContainer: mist,
    onSecondaryContainer: ink,
    surfaceTint: Colors.transparent,
  ),
  dividerColor: line,
  dividerTheme: const DividerThemeData(color: line, thickness: 1, space: 1),
  iconTheme: const IconThemeData(color: ink),
  bottomSheetTheme: const BottomSheetThemeData(
    backgroundColor: panel,
    modalBackgroundColor: panel,
    surfaceTintColor: Colors.transparent,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
  ),
  sliderTheme: const SliderThemeData(
    activeTrackColor: lime,
    inactiveTrackColor: line,
    thumbColor: lime,
    overlayColor: Color(0x22d4ff00),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: lime,
      foregroundColor: canvas,
      textStyle: buttonStyle,
      minimumSize: const Size(64, 48),
      shape: const RoundedRectangleBorder(borderRadius: round),
    ),
  ),
  textButtonTheme: TextButtonThemeData(
    style: TextButton.styleFrom(foregroundColor: ink),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      backgroundColor: mist,
      foregroundColor: ink,
      side: outline,
      minimumSize: const Size(64, 48),
      shape: const RoundedRectangleBorder(borderRadius: round),
    ),
  ),
);
