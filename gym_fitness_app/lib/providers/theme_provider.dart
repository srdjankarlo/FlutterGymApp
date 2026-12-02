import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_theme.dart';

/// Stores the theme settings (same options as Offbeat Player's settings).
class ThemeProvider extends ChangeNotifier {
  final SharedPreferences _prefs;

  AppThemeMode _mode;
  int _accentIndex;
  bool _dynamicColor;

  /// Set by the app once it knows whether the phone offers wallpaper colors
  /// (Android 12+). Used by the settings page to show/hide the switch.
  bool dynamicColorAvailable = false;

  ThemeProvider(this._prefs)
      : _mode = AppThemeMode.values.firstWhere(
          (m) => m.name == _prefs.getString('theme_mode'),
          orElse: () => AppThemeMode.system,
        ),
        _accentIndex = _prefs.getInt('accent_index') ?? _migrateOldScheme(_prefs),
        _dynamicColor = _prefs.getBool('dynamic_color') ?? false;

  /// The old app had 'Cold' / 'Warm' / 'Max Contrast' schemes; map them to the
  /// closest accent so users keep a similar look after updating.
  static int _migrateOldScheme(SharedPreferences prefs) {
    switch (prefs.getString('selectedColorScheme')) {
      case 'Warm':
        return 4; // Orange
      case 'Max Contrast':
        return 1; // Blue
      case 'Cold':
        return 2; // Teal
      default:
        return 2; // Teal – closest to the original default
    }
  }

  AppThemeMode get mode => _mode;
  int get accentIndex => _accentIndex;
  bool get dynamicColor => _dynamicColor;
  Color get accent => accentColors[_accentIndex.clamp(0, accentColors.length - 1)].$2;

  ThemeMode get materialThemeMode => switch (_mode) {
        AppThemeMode.system => ThemeMode.system,
        AppThemeMode.light => ThemeMode.light,
        AppThemeMode.dark || AppThemeMode.black => ThemeMode.dark,
      };

  bool get isBlack => _mode == AppThemeMode.black;

  void setMode(AppThemeMode mode) {
    _mode = mode;
    _prefs.setString('theme_mode', mode.name);
    notifyListeners();
  }

  void setAccent(int index) {
    _accentIndex = index;
    _dynamicColor = false;
    _prefs.setInt('accent_index', index);
    _prefs.setBool('dynamic_color', false);
    notifyListeners();
  }

  void setDynamicColor(bool on) {
    _dynamicColor = on;
    _prefs.setBool('dynamic_color', on);
    notifyListeners();
  }
}
