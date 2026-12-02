import 'package:flutter/material.dart';

import 'exercise_log_page.dart';
import 'muscles_page.dart';
import 'personal_records_page.dart';
import 'routines_page.dart';
import 'settings_page.dart';

class _MenuItem {
  final String title;
  final String subtitle;
  final IconData icon;
  final WidgetBuilder page;

  const _MenuItem(this.title, this.subtitle, this.icon, this.page);
}

class StartingPage extends StatelessWidget {
  const StartingPage({super.key});

  static final List<_MenuItem> _items = [
    _MenuItem('Muscles', 'Exercises by muscle group', Icons.fitness_center,
        (_) => const MusclesPage()),
    _MenuItem('Routines', 'Your workout plans', Icons.playlist_play_rounded,
        (_) => const RoutinesPage()),
    _MenuItem('Exercise Log', 'Everything you have done', Icons.history,
        (_) => const ExerciseLogPage()),
    _MenuItem('Personal Records', 'Your best lifts', Icons.emoji_events_outlined,
        (_) => const PersonalRecordsPage()),
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gym Fitness App'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsPage()),
            ),
          ),
        ],
      ),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _items.length,
        separatorBuilder: (_, i) => const SizedBox(height: 12),
        itemBuilder: (context, i) {
          final item = _items[i];
          return Card(
            color: scheme.primaryContainer,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: item.page)),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(color: scheme.primary, shape: BoxShape.circle),
                      child: Icon(item.icon, color: scheme.onPrimary, size: 28),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: scheme.onPrimaryContainer,
                            ),
                          ),
                          Text(
                            item.subtitle,
                            style: TextStyle(
                              color: scheme.onPrimaryContainer.withValues(alpha: 0.75),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, color: scheme.onPrimaryContainer),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
