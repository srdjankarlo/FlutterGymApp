/// A saved workout routine, e.g. "Push day".
class RoutineModel {
  final int? id;
  final String name;
  final String? notes;
  final DateTime createdAt;

  RoutineModel({
    this.id,
    required this.name,
    this.notes,
    required this.createdAt,
  });

  RoutineModel copyWith({String? name, String? notes}) => RoutineModel(
        id: id,
        name: name ?? this.name,
        notes: notes ?? this.notes,
        createdAt: createdAt,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'notes': notes,
        'created_at': createdAt.toIso8601String(),
      };

  factory RoutineModel.fromMap(Map<String, dynamic> map) => RoutineModel(
        id: map['id'] as int?,
        name: map['name'] as String,
        notes: map['notes'] as String?,
        createdAt: DateTime.tryParse(map['created_at'] as String? ?? '') ?? DateTime.now(),
      );
}

/// One exercise inside a routine, with its targets.
class RoutineExerciseModel {
  final int? id;
  final int routineId;
  final int exerciseId;
  final int position;
  final int targetSets;
  final int targetReps;

  /// Filled in when loaded with a JOIN on the exercises table.
  final String? exerciseName;
  final String? exerciseImage;

  RoutineExerciseModel({
    this.id,
    required this.routineId,
    required this.exerciseId,
    required this.position,
    this.targetSets = 3,
    this.targetReps = 10,
    this.exerciseName,
    this.exerciseImage,
  });

  RoutineExerciseModel copyWith({int? position, int? targetSets, int? targetReps}) =>
      RoutineExerciseModel(
        id: id,
        routineId: routineId,
        exerciseId: exerciseId,
        position: position ?? this.position,
        targetSets: targetSets ?? this.targetSets,
        targetReps: targetReps ?? this.targetReps,
        exerciseName: exerciseName,
        exerciseImage: exerciseImage,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'routine_id': routineId,
        'exercise_id': exerciseId,
        'position': position,
        'target_sets': targetSets,
        'target_reps': targetReps,
      };

  factory RoutineExerciseModel.fromMap(Map<String, dynamic> map) => RoutineExerciseModel(
        id: map['id'] as int?,
        routineId: map['routine_id'] as int,
        exerciseId: map['exercise_id'] as int,
        position: map['position'] as int? ?? 0,
        targetSets: map['target_sets'] as int? ?? 3,
        targetReps: map['target_reps'] as int? ?? 10,
        exerciseName: map['exercise_name'] as String?,
        exerciseImage: map['exercise_image'] as String?,
      );
}
