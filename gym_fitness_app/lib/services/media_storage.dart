import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../database/app_database.dart';
import '../models/exercise_media_model.dart';

/// Picks photos/videos and keeps a private copy inside the app's storage, so
/// they don't disappear when the user cleans their gallery or the picker cache.
class MediaStorage {
  MediaStorage._();

  static final ImagePicker _picker = ImagePicker();

  static const _videoExtensions = {
    '.mp4', '.mov', '.m4v', '.3gp', '.mkv', '.webm', '.avi',
  };

  static bool isVideoPath(String path) =>
      _videoExtensions.contains(p.extension(path).toLowerCase());

  /// Gallery: several photos and videos at once.
  static Future<List<XFile>> pickFromGallery() => _picker.pickMultipleMedia(
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );

  static Future<XFile?> takePhoto() => _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );

  static Future<XFile?> recordVideo() => _picker.pickVideo(
        source: ImageSource.camera,
        maxDuration: const Duration(minutes: 3),
      );

  /// Copies [files] into app storage and records them for [exerciseId],
  /// appended after [startPosition]. Returns the saved rows.
  static Future<List<ExerciseMediaModel>> saveForExercise(
    int exerciseId,
    List<XFile> files, {
    required int startPosition,
    bool? forceVideo,
  }) async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'exercise_media', '$exerciseId'));
    await dir.create(recursive: true);

    final saved = <ExerciseMediaModel>[];
    var position = startPosition;
    for (final file in files) {
      final isVideo = forceVideo ?? isVideoPath(file.path);
      var ext = p.extension(file.path);
      if (ext.isEmpty) ext = isVideo ? '.mp4' : '.jpg';
      final dest = p.join(
        dir.path,
        '${DateTime.now().microsecondsSinceEpoch}_${saved.length}$ext',
      );
      await file.saveTo(dest);

      final media = ExerciseMediaModel(
        exerciseId: exerciseId,
        type: isVideo ? MediaType.video : MediaType.image,
        path: dest,
        position: position++,
      );
      final id = await AppDatabase.instance.insertMedia(media);
      saved.add(ExerciseMediaModel(
        id: id,
        exerciseId: media.exerciseId,
        type: media.type,
        path: media.path,
        position: media.position,
      ));
    }
    return saved;
  }
}
