import 'package:flutter/material.dart';

import '../database/app_database.dart';
import '../models/routine_model.dart';
import 'routine_detail_page.dart';

/// Main-menu "Routines": list of the user's workout routines.
class RoutinesPage extends StatefulWidget {
  const RoutinesPage({super.key});

  @override
  State<RoutinesPage> createState() => _RoutinesPageState();
}

class _RoutinesPageState extends State<RoutinesPage> {
  List<Map<String, dynamic>>? _routines;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rows = await AppDatabase.instance.getRoutinesWithCounts();
    if (mounted) setState(() => _routines = rows);
  }

  Future<void> _create() async {
    final name = await askRoutineName(context, title: 'New routine');
    if (name == null) return;
    final id = await AppDatabase.instance
        .insertRoutine(RoutineModel(name: name, createdAt: DateTime.now()));
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => RoutineDetailPage(routineId: id)),
    );
    _load();
  }

  Future<void> _delete(RoutineModel r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Delete "${r.name}"?'),
        content: const Text('Only the routine is deleted. Your logged sets stay.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    await AppDatabase.instance.deleteRoutine(r.id!);
    _load();
  }

  Future<void> _rename(RoutineModel r) async {
    final name = await askRoutineName(context, title: 'Rename routine', initial: r.name);
    if (name == null) return;
    await AppDatabase.instance.updateRoutine(r.copyWith(name: name));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final routines = _routines;
    return Scaffold(
      appBar: AppBar(title: const Text('Routines')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _create,
        icon: const Icon(Icons.add),
        label: const Text('New routine'),
      ),
      body: routines == null
          ? const Center(child: CircularProgressIndicator())
          : routines.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.playlist_add, size: 64, color: scheme.onSurfaceVariant),
                        const SizedBox(height: 12),
                        const Text(
                          'No routines yet',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Create one, e.g. "Push day" or "Full body A", and add its exercises.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
                  itemCount: routines.length,
                  itemBuilder: (context, i) {
                    final row = routines[i];
                    final r = RoutineModel.fromMap(row);
                    final count = row['exercise_count'] as int? ?? 0;
                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 5),
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        contentPadding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
                        leading: CircleAvatar(
                          backgroundColor: scheme.primary,
                          foregroundColor: scheme.onPrimary,
                          child: const Icon(Icons.playlist_play_rounded),
                        ),
                        title: Text(r.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('$count exercise${count == 1 ? '' : 's'}'),
                        onTap: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => RoutineDetailPage(routineId: r.id!)),
                          );
                          _load();
                        },
                        trailing: PopupMenuButton<String>(
                          onSelected: (v) => v == 'rename' ? _rename(r) : _delete(r),
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'rename', child: Text('Rename')),
                            PopupMenuItem(value: 'delete', child: Text('Delete')),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}

/// Small dialog asking for a routine name. Returns null when cancelled.
Future<String?> askRoutineName(BuildContext context,
    {required String title, String initial = ''}) async {
  final controller = TextEditingController(text: initial);
  final result = await showDialog<String>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(labelText: 'Name', hintText: 'e.g. Push day'),
        onSubmitted: (v) => Navigator.pop(d, v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(d, controller.text), child: const Text('Save')),
      ],
    ),
  );
  // The controller isn't disposed here on purpose: the dialog is still
  // animating out and would use a disposed controller.
  final name = result?.trim();
  return (name == null || name.isEmpty) ? null : name;
}
