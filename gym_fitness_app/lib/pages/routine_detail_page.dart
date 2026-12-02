import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../database/app_database.dart';
import '../models/routine_model.dart';
import '../providers/unit_provider.dart';
import 'exercise_info_page.dart';
import 'exercise_picker_page.dart';
import 'routines_page.dart' show askRoutineName;
import 'sets_page.dart';

/// One routine: its exercises (drag to reorder), targets, today's progress,
/// and a "Start workout" button that walks through the exercises in order.
class RoutineDetailPage extends StatefulWidget {
  final int routineId;

  const RoutineDetailPage({super.key, required this.routineId});

  @override
  State<RoutineDetailPage> createState() => _RoutineDetailPageState();
}

class _RoutineDetailPageState extends State<RoutineDetailPage> {
  RoutineModel? _routine;
  List<RoutineExerciseModel> _items = [];
  Map<int, int> _doneToday = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = AppDatabase.instance;
    final routine = await db.getRoutine(widget.routineId);
    final items = await db.getRoutineExercises(widget.routineId);
    final done = await db.getTodaySetCounts(items.map((e) => e.exerciseId).toSet().toList());
    if (!mounted) return;
    setState(() {
      _routine = routine;
      _items = items;
      _doneToday = done;
      _loading = false;
    });
  }

  bool _isDone(RoutineExerciseModel item) => (_doneToday[item.exerciseId] ?? 0) >= item.targetSets;

  // ---------- actions ----------

  Future<void> _addExercises() async {
    final ids = await Navigator.push<List<int>>(
      context,
      MaterialPageRoute(
        builder: (_) => ExercisePickerPage(alreadyAdded: _items.map((e) => e.exerciseId).toSet()),
      ),
    );
    if (ids == null || ids.isEmpty) return;
    await AppDatabase.instance.addExercisesToRoutine(widget.routineId, ids);
    _load();
  }

  Future<void> _rename() async {
    final r = _routine;
    if (r == null) return;
    final name = await askRoutineName(context, title: 'Rename routine', initial: r.name);
    if (name == null) return;
    await AppDatabase.instance.updateRoutine(r.copyWith(name: name));
    _load();
  }

  Future<void> _onReorder(int oldIndex, int newIndex) async {
    if (newIndex > oldIndex) newIndex -= 1;
    final list = [..._items];
    list.insert(newIndex, list.removeAt(oldIndex));
    setState(() => _items = list);
    await AppDatabase.instance.reorderRoutineExercises(list);
  }

  Future<void> _remove(RoutineExerciseModel item) async {
    await AppDatabase.instance.deleteRoutineExercise(item.id!);
    _load();
  }

  Future<void> _editTargets(RoutineExerciseModel item) async {
    final sets = TextEditingController(text: '${item.targetSets}');
    final reps = TextEditingController(text: '${item.targetReps}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(item.exerciseName ?? 'Targets'),
        content: Row(
          children: [
            Expanded(
              child: TextField(
                controller: sets,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Sets'),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Text('×', style: TextStyle(fontSize: 22)),
            ),
            Expanded(
              child: TextField(
                controller: reps,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Reps'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok != true) return;
    final s = int.tryParse(sets.text.trim());
    final r = int.tryParse(reps.text.trim());
    if (s == null || r == null || s < 1 || r < 1) return;
    await AppDatabase.instance.updateRoutineExercise(item.copyWith(targetSets: s, targetReps: r));
    _load();
  }

  /// Opens exercise [index]; "Next" in the sets screen moves on to the
  /// following one, the back button stops the walk-through.
  Future<void> _runFrom(int index) async {
    final routine = _routine;
    if (routine == null) return;
    var i = index;
    while (mounted && i < _items.length) {
      final item = _items[i];
      final next = i + 1 < _items.length ? _items[i + 1].exerciseName : null;
      final unit = context.read<UnitProvider>().unit;
      final goNext = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => SetsPage(
            exerciseId: item.exerciseId,
            exerciseName: item.exerciseName ?? 'Exercise',
            unitSetting: unit,
            routine: RoutineContext(
              routineName: routine.name,
              position: i + 1,
              total: _items.length,
              targetSets: item.targetSets,
              targetReps: item.targetReps,
              nextExerciseName: next,
            ),
          ),
        ),
      );
      await _load();
      if (goNext != true) return;
      i++;
    }
    if (mounted && i >= _items.length) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Workout complete — nice work! 💪')),
      );
    }
  }

  void _start() {
    final firstOpen = _items.indexWhere((e) => !_isDone(e));
    _runFrom(firstOpen == -1 ? 0 : firstOpen);
  }

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    final routine = _routine;
    return Scaffold(
      appBar: AppBar(
        title: Text(routine?.name ?? 'Routine'),
        actions: [
          IconButton(tooltip: 'Rename', icon: const Icon(Icons.edit_outlined), onPressed: _rename),
        ],
      ),
      floatingActionButton: _loading
          ? null
          : FloatingActionButton.extended(
              onPressed: _addExercises,
              icon: const Icon(Icons.add),
              label: const Text('Add exercises'),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : routine == null
              ? const Center(child: Text('This routine no longer exists.'))
              : _items.isEmpty
                  ? _empty()
                  : ReorderableListView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 96),
                      buildDefaultDragHandles: false,
                      header: _startHeader(),
                      itemCount: _items.length,
                      onReorder: _onReorder,
                      itemBuilder: (context, i) => _tile(i),
                    ),
    );
  }

  Widget _empty() {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.fitness_center, size: 56, color: scheme.onSurfaceVariant),
            const SizedBox(height: 12),
            const Text('No exercises yet', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text('Tap "Add exercises" to build this routine.',
                style: TextStyle(color: scheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }

  Widget _startHeader() {
    final scheme = Theme.of(context).colorScheme;
    final done = _items.where(_isDone).length;
    final allDone = done == _items.length;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: _items.isEmpty ? 0 : done / _items.length,
              minHeight: 8,
              backgroundColor: scheme.surfaceContainerHighest,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Today: $done of ${_items.length} exercises done',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _start,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 18),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            icon: Icon(done == 0 ? Icons.play_arrow_rounded : Icons.replay_rounded),
            label: Text(
              done == 0 ? 'Start workout' : (allDone ? 'Go again' : 'Continue workout'),
              style: const TextStyle(fontSize: 18),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile(int i) {
    final item = _items[i];
    final scheme = Theme.of(context).colorScheme;
    final done = _doneToday[item.exerciseId] ?? 0;
    final complete = _isDone(item);

    return Card(
      key: ValueKey(item.id),
      margin: const EdgeInsets.symmetric(vertical: 4),
      color: complete ? scheme.primaryContainer : null,
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.only(left: 8, right: 0),
        leading: ReorderableDragStartListener(
          index: i,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.drag_indicator, color: scheme.onSurfaceVariant),
              const SizedBox(width: 4),
              _thumb(item),
            ],
          ),
        ),
        title: Text(
          item.exerciseName ?? 'Exercise',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text('${item.targetSets} × ${item.targetReps}  ·  today $done/${item.targetSets}'),
        onTap: () => _runFrom(i),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (complete) Icon(Icons.check_circle, color: scheme.primary),
            PopupMenuButton<String>(
              onSelected: (v) {
                switch (v) {
                  case 'targets':
                    _editTargets(item);
                  case 'info':
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => ExerciseInfoPage(exerciseId: item.exerciseId)),
                    );
                  case 'remove':
                    _remove(item);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'targets', child: Text('Edit sets × reps')),
                PopupMenuItem(value: 'info', child: Text('Exercise info')),
                PopupMenuItem(value: 'remove', child: Text('Remove from routine')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _thumb(RoutineExerciseModel item) {
    final path = item.exerciseImage;
    Widget child;
    if (path == null) {
      child = const Icon(Icons.fitness_center);
    } else if (path.startsWith('assets/')) {
      child = Image.asset(path, fit: BoxFit.contain);
    } else {
      child = Image.file(
        File(path),
        fit: BoxFit.cover,
        errorBuilder: (context, error, stack) => const Icon(Icons.fitness_center),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(width: 48, height: 48, child: child),
    );
  }
}
