class ExerciseModel {
  final int? id;
  final List<int> primaryMuscleIDs;
  final String name;
  final String? image;
  final List<int>? secondaryMuscleIDs;

  /// Free-text "how to perform" explanation shown on the exercise info page.
  final String? description;

  ExerciseModel({
    this.id,
    required this.primaryMuscleIDs,
    required this.name,
    this.image,
    this.secondaryMuscleIDs,
    this.description,
  });

  ExerciseModel copyWith({
    int? id,
    List<int>? primaryMuscleIDs,
    String? name,
    String? image,
    List<int>? secondaryMuscleIDs,
    bool clearSecondary = false,
    String? description,
  }) {
    return ExerciseModel(
      id: id ?? this.id,
      primaryMuscleIDs: primaryMuscleIDs ?? this.primaryMuscleIDs,
      name: name ?? this.name,
      image: image ?? this.image,
      secondaryMuscleIDs:
          clearSecondary ? null : (secondaryMuscleIDs ?? this.secondaryMuscleIDs),
      description: description ?? this.description,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'primary_muscle_ids': primaryMuscleIDs.join(','), // stored as CSV
      'name': name,
      'image': image,
      'secondary_muscle_ids': secondaryMuscleIDs?.join(','),
      'description': description,
    };
  }

  static List<int> _parseIds(String? csv) {
    if (csv == null || csv.trim().isEmpty) return [];
    return csv
        .split(',')
        .map((s) => int.tryParse(s.trim()))
        .whereType<int>()
        .toList();
  }

  factory ExerciseModel.fromMap(Map<String, dynamic> map) {
    final secondary = _parseIds(map['secondary_muscle_ids'] as String?);
    return ExerciseModel(
      id: map['id'] as int?,
      primaryMuscleIDs: _parseIds(map['primary_muscle_ids'] as String?),
      name: map['name'] as String,
      image: map['image'] as String?,
      secondaryMuscleIDs: secondary.isEmpty ? null : secondary,
      description: map['description'] as String?,
    );
  }
}
