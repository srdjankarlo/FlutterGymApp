enum MediaType { image, video }

/// One photo or video attached to an exercise (shown on the info page).
class ExerciseMediaModel {
  final int? id;
  final int exerciseId;
  final MediaType type;

  /// Absolute path of the copy kept in the app's own storage.
  final String path;
  final int position;

  ExerciseMediaModel({
    this.id,
    required this.exerciseId,
    required this.type,
    required this.path,
    required this.position,
  });

  bool get isVideo => type == MediaType.video;

  Map<String, dynamic> toMap() => {
        'id': id,
        'exercise_id': exerciseId,
        'type': type.name,
        'path': path,
        'position': position,
      };

  factory ExerciseMediaModel.fromMap(Map<String, dynamic> map) => ExerciseMediaModel(
        id: map['id'] as int?,
        exerciseId: map['exercise_id'] as int,
        type: map['type'] == 'video' ? MediaType.video : MediaType.image,
        path: map['path'] as String,
        position: map['position'] as int? ?? 0,
      );
}
