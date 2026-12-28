import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeController extends ValueNotifier<ThemeMode> {
  static const key = 'themeMode';
  final SharedPreferences preferences;

  ThemeController(this.preferences)
    : super(switch (preferences.getString(key)) {
        'light' => ThemeMode.light,
        'system' => ThemeMode.system,
        _ => ThemeMode.dark,
      });

  Future<void> select(ThemeMode mode) async {
    if (mode == value) return;
    value = mode;
    await preferences.setString(key, mode.name);
  }
}
