import 'package:flutter/material.dart';

import '../database/app_database.dart';
import '../models/exercise_model.dart';
import '../models/muscle_model.dart';

/// Lets the user tick several exercises (grouped by main muscle, searchable).
/// Pops with the selected exercise ids in the order they were ticked.
class ExercisePickerPage extends StatefulWidget {
  final Set<int> alreadyAdded;

  const ExercisePickerPage({super.key, this.alreadyAdded = const {}});

  @override
  State<ExercisePickerPage> createState() => _ExercisePickerPageState();
}

class _ExercisePickerPageState extends State<ExercisePickerPage> {
  List<ExerciseModel> _exercises = [];
  List<MuscleModel> _muscles = [];
  final List<int> _selected = [];
  String _query = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final exercises = await AppDatabase.instance.getAllExercises();
    final muscles = await AppDatabase.instance.getAllMuscles();
    exercises.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    if (!mounted) return;
    setState(() {
      _exercises = exercises;
      _muscles = muscles;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final q = _query.trim().toLowerCase();
    final visible = q.isEmpty
        ? _exercises
        : _exercises.where((e) => e.name.toLowerCase().contains(q)).toList();

    // Group by the first primary muscle, in the muscle table's order.
    final groups = <MuscleModel, List<ExerciseModel>>{};
    final other = <ExerciseModel>[];
    for (final e in visible) {
      final first = e.primaryMuscleIDs.isEmpty ? null : e.primaryMuscleIDs.first;
      final muscle = _muscles.where((m) => m.id == first).firstOrNull;
      if (muscle == null) {
        other.add(e);
      } else {
        groups.putIfAbsent(muscle, () => []).add(e);
      }
    }
    final orderedMuscles = _muscles.where(groups.containsKey).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Add exercises')),
      floatingActionButton: _selected.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: () => Navigator.pop(context, List<int>.from(_selected)),
              icon: const Icon(Icons.check),
              label: Text('Add ${_selected.length}'),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Search exercises',
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.only(bottom: 96),
                    children: [
                      for (final m in orderedMuscles) ...[
                        _header(m.name, scheme),
                        ...groups[m]!.map(_tile),
                      ],
                      if (other.isNotEmpty) ...[
                        _header('Other', scheme),
                        ...other.map(_tile),
                      ],
                      if (visible.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(32),
                          child: Center(child: Text('No exercises found')),
                        ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _header(String title, ColorScheme scheme) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(
          title,
          style: TextStyle(fontWeight: FontWeight.bold, color: scheme.primary),
        ),
      );

  Widget _tile(ExerciseModel e) {
    final id = e.id!;
    final checked = _selected.contains(id);
    return CheckboxListTile(
      value: checked,
      title: Text(e.name),
      subtitle: widget.alreadyAdded.contains(id) ? const Text('Already in this routine') : null,
      onChanged: (v) => setState(() {
        if (v == true) {
          _selected.add(id);
        } else {
          _selected.remove(id);
        }
      }),
    );
  }
}
