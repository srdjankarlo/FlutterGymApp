import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pages/starting_page.dart';
import 'providers/theme_provider.dart';
import 'providers/unit_provider.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  // Needed because we await plugins (SharedPreferences) before runApp().
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => UnitProvider()),
        ChangeNotifierProvider(create: (_) => ThemeProvider(prefs)),
      ],
      child: const GymFitnessApp(),
    ),
  );
}

class GymFitnessApp extends StatelessWidget {
  const GymFitnessApp({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();

    // DynamicColorBuilder hands us the phone's wallpaper palette on Android 12+
    // (null on older phones), exactly like Offbeat's "Use wallpaper colors".
    return DynamicColorBuilder(
      builder: (ColorScheme? lightDynamic, ColorScheme? darkDynamic) {
        theme.dynamicColorAvailable = lightDynamic != null && darkDynamic != null;
        final useDynamic = theme.dynamicColor && theme.dynamicColorAvailable;

        final ColorScheme light;
        final ColorScheme dark;
        if (useDynamic) {
          light = lightDynamic!;
          dark = theme.isBlack ? blackify(darkDynamic!) : darkDynamic!;
        } else {
          light = accentScheme(theme.accent, dark: false, black: false);
          dark = accentScheme(theme.accent, dark: true, black: theme.isBlack);
        }

        return MaterialApp(
          title: 'Gym Fitness App',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(light),
          darkTheme: buildTheme(dark),
          themeMode: theme.materialThemeMode,
          home: const StartingPage(),
        );
      },
    );
  }
}
