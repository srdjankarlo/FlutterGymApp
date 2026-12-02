import 'package:flutter/material.dart';

/// Theme system ported from Offbeat Player (ui/theme/Theme.kt).
///
/// - 4 theme modes: follow system, light, dark, pure black (AMOLED)
/// - 8 accent colors
/// - optional wallpaper ("Material You") colors on Android 12+

enum AppThemeMode {
  system('Follow system'),
  light('Light'),
  dark('Dark'),
  black('Pure black (AMOLED)');

  final String label;
  const AppThemeMode(this.label);
}

const List<(String, Color)> accentColors = [
  ('Violet', Color(0xFF7C4DFF)),
  ('Blue', Color(0xFF2979FF)),
  ('Teal', Color(0xFF00BFA5)),
  ('Green', Color(0xFF43A047)),
  ('Orange', Color(0xFFFF6D00)),
  ('Red', Color(0xFFE53935)),
  ('Pink', Color(0xFFEC407A)),
  ('Amber', Color(0xFFFFB300)),
];

Color _lerp(Color a, Color b, double t) => Color.lerp(a, b, t)!;

/// Same recipe as Offbeat's `accentScheme()`: a seeded scheme with the
/// key roles overridden so the accent stays vivid and dark greys stay visible.
ColorScheme accentScheme(Color accent, {required bool dark, required bool black}) {
  if (dark) {
    final bg = black ? Colors.black : const Color(0xFF121212);
    // On pure black these greys must stay clearly visible (tracks, switches, cards)
    final surfaceVariant = black ? const Color(0xFF2C2C2C) : const Color(0xFF2A2A2E);
    return ColorScheme.fromSeed(seedColor: accent, brightness: Brightness.dark).copyWith(
      primary: _lerp(accent, Colors.white, 0.15),
      onPrimary: Colors.black,
      primaryContainer: _lerp(accent, bg, 0.6),
      onPrimaryContainer: Colors.white,
      secondary: _lerp(accent, Colors.white, 0.35),
      onSecondary: Colors.black,
      secondaryContainer: _lerp(accent, bg, 0.75),
      onSecondaryContainer: Colors.white,
      surface: bg,
      onSurface: Colors.white,
      surfaceContainerLowest: bg,
      surfaceContainerLow: black ? const Color(0xFF0C0C0C) : const Color(0xFF181818),
      surfaceContainer: black ? const Color(0xFF121212) : const Color(0xFF1C1C1F),
      surfaceContainerHigh: black ? const Color(0xFF1A1A1A) : const Color(0xFF242428),
      surfaceContainerHighest: surfaceVariant,
      onSurfaceVariant: const Color(0xFFC4C4CC),
      outline: const Color(0xFF8A8A92),
      outlineVariant: const Color(0xFF4A4A50),
    );
  }
  return ColorScheme.fromSeed(seedColor: accent, brightness: Brightness.light).copyWith(
    primary: accent,
    onPrimary: Colors.white,
    primaryContainer: _lerp(accent, Colors.white, 0.8),
    onPrimaryContainer: Colors.black,
    secondary: _lerp(accent, Colors.black, 0.2),
    onSecondary: Colors.white,
    secondaryContainer: _lerp(accent, Colors.white, 0.85),
    onSecondaryContainer: Colors.black,
  );
}

/// Turns a dynamic (wallpaper) dark scheme into a pure-black one.
ColorScheme blackify(ColorScheme s) => s.copyWith(
      surface: Colors.black,
      surfaceContainerLowest: Colors.black,
      surfaceContainerLow: const Color(0xFF0C0C0C),
      surfaceContainer: const Color(0xFF121212),
      surfaceContainerHigh: const Color(0xFF1A1A1A),
      surfaceContainerHighest: const Color(0xFF2C2C2C),
    );

ThemeData buildTheme(ColorScheme scheme) {
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: scheme.surfaceContainerHigh,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    drawerTheme: DrawerThemeData(backgroundColor: scheme.surfaceContainer),
    dialogTheme: DialogThemeData(backgroundColor: scheme.surfaceContainerHigh),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surfaceContainerHigh,
      showDragHandle: true,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
      ),
    ),
    inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant),
  );
}
