import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/theme_provider.dart';
import '../providers/unit_provider.dart';
import '../theme/app_theme.dart';

/// Settings screen laid out like Offbeat Player's SettingsScreen.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final units = context.watch<UnitProvider>();
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        children: [
          const _Section('Theme'),
          for (final mode in AppThemeMode.values)
            InkWell(
              onTap: () => theme.setMode(mode),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    // Drawn by hand instead of Radio(groupValue:), which is
                    // deprecated in recent Flutter versions.
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Icon(
                        theme.mode == mode
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        color: theme.mode == mode ? scheme.primary : scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(mode.label, style: text.bodyLarge),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          Text('Accent color', style: text.bodyLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (var i = 0; i < accentColors.length; i++)
                _AccentDot(
                  color: accentColors[i].$2,
                  name: accentColors[i].$1,
                  selected: theme.accentIndex == i && !theme.dynamicColor,
                  onTap: () => theme.setAccent(i),
                ),
            ],
          ),
          if (theme.dynamicColorAvailable) ...[
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Use wallpaper colors'),
              subtitle: const Text("Material You colors from your phone's wallpaper"),
              value: theme.dynamicColor,
              onChanged: theme.setDynamicColor,
            ),
          ],
          const Divider(height: 32),
          const _Section('Units'),
          Text('Preferred weight unit', style: text.bodyLarge),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'kg', label: Text('kg')),
              ButtonSegment(value: 'lbs', label: Text('lbs')),
            ],
            selected: {units.unit},
            onSelectionChanged: (s) => units.setUnit(s.first),
          ),
          const Divider(height: 32),
          const _Section('About'),
          Text('Gym Fitness App 1.1', style: text.bodyLarge),
          Text(
            'All your workouts, photos and videos stay on your phone.',
            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  const _Section(this.title);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: Theme.of(context)
            .textTheme
            .titleSmall
            ?.copyWith(fontWeight: FontWeight.bold, color: scheme.primary),
      ),
    );
  }
}

class _AccentDot extends StatelessWidget {
  final Color color;
  final String name;
  final bool selected;
  final VoidCallback onTap;

  const _AccentDot({
    required this.color,
    required this.name,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: name,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: selected
                ? Border.all(color: Theme.of(context).colorScheme.onSurface, width: 3)
                : null,
          ),
          child: selected ? const Icon(Icons.check, color: Colors.white) : null,
        ),
      ),
    );
  }
}
