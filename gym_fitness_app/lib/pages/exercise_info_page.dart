import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../database/app_database.dart';
import '../models/exercise_media_model.dart';
import '../models/exercise_model.dart';
import '../models/muscle_model.dart';
import '../services/media_storage.dart';
import '../widgets/media_views.dart';

/// Exercise "Info" screen: a slider with the exercise's photos and videos and
/// an explanation of how to perform it underneath. Everything is editable.
class ExerciseInfoPage extends StatefulWidget {
  final int exerciseId;

  const ExerciseInfoPage({super.key, required this.exerciseId});

  @override
  State<ExerciseInfoPage> createState() => _ExerciseInfoPageState();
}

class _ExerciseInfoPageState extends State<ExerciseInfoPage> {
  final _pages = PageController();
  final _descController = TextEditingController();

  ExerciseModel? _exercise;
  List<ExerciseMediaModel> _media = [];
  Map<int, MuscleModel> _muscles = {};
  bool _loading = true;
  bool _editing = false;
  bool _busy = false; // while copying picked files
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _pages.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final db = AppDatabase.instance;
    final exercise = await db.getExercise(widget.exerciseId);
    final media = await db.getMediaForExercise(widget.exerciseId);
    final muscles = await db.getAllMuscles();
    if (!mounted) return;
    setState(() {
      _exercise = exercise;
      _media = media;
      _muscles = {for (final m in muscles) m.id: m};
      _descController.text = exercise?.description ?? '';
      _index = _index.clamp(0, media.isEmpty ? 0 : media.length - 1);
      _loading = false;
    });
  }

  // ---------- editing ----------

  bool get _descriptionChanged =>
      _descController.text.trim() != (_exercise?.description ?? '').trim();

  Future<void> _saveDescription() async {
    if (!_descriptionChanged) return;
    final text = _descController.text.trim();
    await AppDatabase.instance
        .updateExerciseDescription(widget.exerciseId, text.isEmpty ? null : text);
    _exercise = _exercise?.copyWith(description: text);
    if (text.isEmpty) {
      // copyWith can't set null, so reload to get a clean model.
      _exercise = await AppDatabase.instance.getExercise(widget.exerciseId);
    }
  }

  Future<void> _toggleEditing() async {
    if (_editing) {
      await _saveDescription();
      FocusManager.instance.primaryFocus?.unfocus();
    }
    if (mounted) setState(() => _editing = !_editing);
  }

  Future<void> _addMedia(Future<List<XFile>> Function() pick, {bool? video}) async {
    final List<XFile> files;
    try {
      files = await pick();
    } catch (e) {
      _snack('Could not open picker: $e');
      return;
    }
    if (files.isEmpty) return;

    setState(() => _busy = true);
    try {
      final saved = await MediaStorage.saveForExercise(
        widget.exerciseId,
        files,
        startPosition: _media.length,
        forceVideo: video,
      );
      if (!mounted) return;
      final firstNew = _media.length;
      setState(() => _media = [..._media, ...saved]);
      // Jump to the first newly added item.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_pages.hasClients) _pages.jumpToPage(firstNew);
      });
    } catch (e) {
      _snack('Could not save file: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showAddSheet() {
    showModalBottomSheet(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Photos & videos from gallery'),
              onTap: () {
                Navigator.pop(sheet);
                _addMedia(MediaStorage.pickFromGallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () {
                Navigator.pop(sheet);
                _addMedia(() async {
                  final f = await MediaStorage.takePhoto();
                  return f == null ? <XFile>[] : [f];
                }, video: false);
              },
            ),
            ListTile(
              leading: const Icon(Icons.videocam_outlined),
              title: const Text('Record a video'),
              onTap: () {
                Navigator.pop(sheet);
                _addMedia(() async {
                  final f = await MediaStorage.recordVideo();
                  return f == null ? <XFile>[] : [f];
                }, video: true);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteCurrent() async {
    if (_media.isEmpty) return;
    final item = _media[_index];
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(item.isVideo ? 'Delete video?' : 'Delete photo?'),
        content: const Text('It will be removed from this exercise and from the app storage.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    await AppDatabase.instance.deleteMedia(item);
    final rest = [..._media]..removeAt(_index);
    await AppDatabase.instance.reorderMedia(rest);
    if (!mounted) return;
    setState(() {
      _media = rest;
      if (_index >= _media.length) _index = _media.isEmpty ? 0 : _media.length - 1;
    });
  }

  Future<void> _moveCurrent(int delta) async {
    final target = _index + delta;
    if (target < 0 || target >= _media.length) return;
    final list = [..._media];
    final item = list.removeAt(_index);
    list.insert(target, item);
    setState(() {
      _media = list;
      _index = target;
    });
    _pages.jumpToPage(target);
    await AppDatabase.instance.reorderMedia(list);
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    final exercise = _exercise;
    return PopScope(
      // Leaving while editing keeps the text the user typed.
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && _editing) _saveDescription();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(exercise?.name ?? 'Exercise info'),
          actions: [
            if (!_loading && exercise != null)
              IconButton(
                tooltip: _editing ? 'Done' : 'Edit',
                icon: Icon(_editing ? Icons.check : Icons.edit_outlined),
                onPressed: _toggleEditing,
              ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : exercise == null
                ? const Center(child: Text('This exercise no longer exists.'))
                : _buildBody(exercise),
      ),
    );
  }

  Widget _buildBody(ExerciseModel exercise) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final primary = exercise.primaryMuscleIDs.map((id) => _muscles[id]?.name).whereType<String>();
    final secondary =
        (exercise.secondaryMuscleIDs ?? []).map((id) => _muscles[id]?.name).whereType<String>();

    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        _buildSlider(exercise),
        if (_editing) _buildEditBar(),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final name in primary)
                Chip(
                  label: Text(name),
                  backgroundColor: scheme.primaryContainer,
                  labelStyle: TextStyle(color: scheme.onPrimaryContainer),
                  side: BorderSide.none,
                ),
              for (final name in secondary)
                Chip(
                  label: Text(name),
                  backgroundColor: scheme.surfaceContainerHighest,
                  side: BorderSide.none,
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
          child: Text(
            'How to perform',
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold, color: scheme.primary),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _editing
              ? TextField(
                  controller: _descController,
                  minLines: 6,
                  maxLines: null,
                  keyboardType: TextInputType.multiline,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText: 'Starting position, movement, breathing, common mistakes…',
                    alignLabelWithHint: true,
                  ),
                )
              : (exercise.description?.trim().isNotEmpty ?? false)
                  ? SelectableText(exercise.description!, style: text.bodyLarge?.copyWith(height: 1.5))
                  : Text(
                      'No explanation yet. Tap the pencil icon to add one.',
                      style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                    ),
        ),
      ],
    );
  }

  Widget _buildSlider(ExerciseModel exercise) {
    final scheme = Theme.of(context).colorScheme;
    final height = MediaQuery.sizeOf(context).width * 0.8;

    if (_media.isEmpty) {
      return Container(
        height: height,
        margin: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Expanded(child: Padding(
              padding: const EdgeInsets.all(16),
              child: _fallbackImage(exercise),
            )),
            Text('No photos or videos yet', style: TextStyle(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 8),
            FilledButton.tonalIcon(
              onPressed: _busy ? null : _showAddSheet,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: const Text('Add photos or videos'),
            ),
            const SizedBox(height: 16),
          ],
        ),
      );
    }

    return Column(
      children: [
        Container(
          height: height,
          margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Stack(
            children: [
              PageView.builder(
                controller: _pages,
                itemCount: _media.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (context, i) {
                  final m = _media[i];
                  return GestureDetector(
                    // Photos open full screen; videos handle their own taps.
                    onTap: m.isVideo
                        ? null
                        : () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => FullscreenMediaPage(media: _media, initialIndex: i),
                              ),
                            ),
                    child: ExerciseMediaView(media: m, active: i == _index),
                  );
                },
              ),
              Positioned(
                top: 10,
                right: 10,
                child: _pill('${_index + 1} / ${_media.length}'),
              ),
              if (_media[_index].isVideo)
                Positioned(
                  top: 10,
                  left: 10,
                  child: IconButton.filledTonal(
                    tooltip: 'Full screen',
                    icon: const Icon(Icons.fullscreen),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => FullscreenMediaPage(media: _media, initialIndex: _index),
                      ),
                    ),
                  ),
                ),
              if (_busy)
                const Positioned.fill(
                  child: ColoredBox(
                    color: Colors.black38,
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ),
            ],
          ),
        ),
        _dots(),
      ],
    );
  }

  Widget _fallbackImage(ExerciseModel exercise) {
    final path = exercise.image;
    if (path == null) return const Icon(Icons.fitness_center, size: 64);
    if (path.startsWith('assets/')) return Image.asset(path, fit: BoxFit.contain);
    return Image.file(
      File(path),
      fit: BoxFit.contain,
      errorBuilder: (context, error, stack) => const Icon(Icons.fitness_center, size: 64),
    );
  }

  Widget _pill(String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(12)),
        child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 12)),
      );

  Widget _dots() {
    if (_media.length < 2) return const SizedBox(height: 8);
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < _media.length; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == _index ? 18 : 7,
            height: 7,
            decoration: BoxDecoration(
              color: i == _index ? scheme.primary : scheme.outlineVariant,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
      ],
    );
  }

  Widget _buildEditBar() {
    final hasMedia = _media.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 4,
        children: [
          FilledButton.tonalIcon(
            onPressed: _busy ? null : _showAddSheet,
            icon: const Icon(Icons.add),
            label: const Text('Add'),
          ),
          if (hasMedia) ...[
            IconButton(
              tooltip: 'Move left',
              onPressed: _index > 0 ? () => _moveCurrent(-1) : null,
              icon: const Icon(Icons.chevron_left),
            ),
            IconButton(
              tooltip: 'Move right',
              onPressed: _index < _media.length - 1 ? () => _moveCurrent(1) : null,
              icon: const Icon(Icons.chevron_right),
            ),
            IconButton(
              tooltip: 'Delete this item',
              onPressed: _deleteCurrent,
              icon: Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      ),
    );
  }
}
