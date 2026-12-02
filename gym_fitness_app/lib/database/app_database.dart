import 'dart:io';

import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

import '../models/muscle_model.dart';
import '../models/exercise_model.dart';
import '../models/set_model.dart';
import '../models/exercise_media_model.dart';
import '../models/routine_model.dart';

class AppDatabase {
  // ====== SINGLETON PATTERN ======
  static final AppDatabase instance = AppDatabase._init();
  static Database? _database;
  static Future<Database>? _opening;

  AppDatabase._init();

  /// Returns the open database.
  ///
  /// Several widgets ask for the database at the same moment (e.g. when a page
  /// is rebuilt after the app comes back from the background). The old version
  /// could start opening it twice in parallel; now every caller waits for the
  /// same opening. If Android ever closed it, it is opened again.
  Future<Database> get database async {
    final db = _database;
    if (db != null && db.isOpen) return db;
    _opening ??= _initDB('gym_fitness.db').then((opened) {
      _database = opened;
      return opened;
    }).whenComplete(() => _opening = null);
    return _opening!;
  }

  // ====== INITIALIZATION ======
  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);
    return await openDatabase(
      path,
      version: 2,
      onConfigure: (db) async {
        // Enable foreign keys for cascading deletes
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await _createDB(db, version);
        await _createV2(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('ALTER TABLE exercises ADD COLUMN description TEXT');
          await _createV2(db);
        }
      },
    );
  }

  /// Version 2 tables: exercise photos/videos and routines.
  /// Runs on fresh installs and as an upgrade for existing users (their data
  /// is kept). The exercises.description column is added in onUpgrade.
  Future<void> _createV2(Database db) async {
    await db.execute('''
      CREATE TABLE exercise_media (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        exercise_id INTEGER NOT NULL,
        type TEXT NOT NULL,
        path TEXT NOT NULL,
        position INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (exercise_id) REFERENCES exercises (id) ON DELETE CASCADE
      );
    ''');
    await db.execute('''
      CREATE TABLE routines (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        notes TEXT,
        created_at TEXT NOT NULL
      );
    ''');
    await db.execute('''
      CREATE TABLE routine_exercises (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        routine_id INTEGER NOT NULL,
        exercise_id INTEGER NOT NULL,
        position INTEGER NOT NULL DEFAULT 0,
        target_sets INTEGER NOT NULL DEFAULT 3,
        target_reps INTEGER NOT NULL DEFAULT 10,
        FOREIGN KEY (routine_id) REFERENCES routines (id) ON DELETE CASCADE,
        FOREIGN KEY (exercise_id) REFERENCES exercises (id) ON DELETE CASCADE
      );
    ''');
  }

  Future<void> _createDB(Database db, int version) async {
    // === Muscles Table ===
    await db.execute('''
      CREATE TABLE muscles (
        id INTEGER PRIMARY KEY,
        name TEXT NOT NULL,
        image TEXT
      );
    ''');

    // === Exercises Table ===
    await db.execute('''
      CREATE TABLE exercises (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        primary_muscle_ids TEXT NOT NULL,
        name TEXT NOT NULL,
        image TEXT,
        secondary_muscle_ids TEXT,
        description TEXT
      );
    ''');

    // === Sets Table with CASCADE DELETE ===
    await db.execute('''
      CREATE TABLE sets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        exercise_id INTEGER NOT NULL,
        set_number INTEGER NOT NULL,
        weight REAL NOT NULL,
        reps INTEGER NOT NULL,
        work_time INTEGER,
        rest_time INTEGER,
        timestamp TEXT NOT NULL,
        FOREIGN KEY (exercise_id) REFERENCES exercises (id) ON DELETE CASCADE
      );
    ''');

    // === Pre-fill muscle groups ===
    final muscles = [
      MuscleModel(id: 1, name: 'Back', image: 'assets/images/back.png'),
      MuscleModel(id: 2, name: 'Chest', image: 'assets/images/chest.png'),
      MuscleModel(id: 3, name: 'Shoulders', image: 'assets/images/shoulders.png'),
      MuscleModel(id: 4, name: 'Biceps', image: 'assets/images/biceps.png'),
      MuscleModel(id: 5, name: 'Triceps', image: 'assets/images/triceps.png'),
      MuscleModel(id: 6, name: 'Forearms', image: 'assets/images/forearms.png'),
      MuscleModel(id: 7, name: 'Abdomen', image: 'assets/images/abdomen.png'),
      MuscleModel(id: 8, name: 'Glutes', image: 'assets/images/glutes.png'),
      MuscleModel(id: 9, name: 'Quadriceps', image: 'assets/images/quadriceps.png'),
      MuscleModel(id: 10, name: 'Hamstrings', image: 'assets/images/hamstrings.png'),
      MuscleModel(id: 11, name: 'Calves', image: 'assets/images/calves.png'),
    ];

    for (final muscle in muscles) {
      await db.insert('muscles', muscle.toMap());
    }

    // === Pre-fill exercises ===
    final exercises = [
      // Back
      ExerciseModel(primaryMuscleIDs: [1], secondaryMuscleIDs: [4,5,6], name: 'Pull-Up', image: 'assets/images/back.png'),
      ExerciseModel(primaryMuscleIDs: [1,10,9], secondaryMuscleIDs: [4,5,6], name: 'Deadlifts', image: 'assets/images/back.png'),
      ExerciseModel(primaryMuscleIDs: [1], secondaryMuscleIDs: [4,5,6], name: 'Barbell Bent-over Row', image: 'assets/images/back.png'),
      ExerciseModel(primaryMuscleIDs: [1,3], secondaryMuscleIDs: [4,6], name: 'Dumbbell Shrugs', image: 'assets/images/back.png'),
      ExerciseModel(primaryMuscleIDs: [1,10], secondaryMuscleIDs: [], name: 'Back Extensions', image: 'assets/images/back.png'),
      ExerciseModel(primaryMuscleIDs: [1], secondaryMuscleIDs: [4,6], name: 'Scapular Pull-Ups', image: 'assets/images/back.png'),
      // Chest
      ExerciseModel(primaryMuscleIDs: [2,3], secondaryMuscleIDs: [5,6], name: 'Push-Ups', image: 'assets/images/chest.png'),
      ExerciseModel(primaryMuscleIDs: [2,3], secondaryMuscleIDs: [5,6], name: 'Bench Press', image: 'assets/images/chest.png'),
      ExerciseModel(primaryMuscleIDs: [2,3], secondaryMuscleIDs: [5,6], name: 'Incline Press', image: 'assets/images/chest.png'),
      ExerciseModel(primaryMuscleIDs: [2,3], secondaryMuscleIDs: [6], name: 'Peck Deck Fly', image: 'assets/images/chest.png'),
      // Shoulders
      ExerciseModel(primaryMuscleIDs: [3], secondaryMuscleIDs: [4,5,6], name: 'Lateral Raise', image: 'assets/images/shoulders.png'),
      ExerciseModel(primaryMuscleIDs: [3,1], secondaryMuscleIDs: [6], name: 'Bent-Over Lateral Raise', image: 'assets/images/shoulders.png'),
      ExerciseModel(primaryMuscleIDs: [3,2], secondaryMuscleIDs: [5,6], name: 'Standing Front Press', image: 'assets/images/shoulders.png'),
      ExerciseModel(primaryMuscleIDs: [3,2], secondaryMuscleIDs: [6], name: 'Cable Lateral Raise', image: 'assets/images/shoulders.png'),
      ExerciseModel(primaryMuscleIDs: [3,1], secondaryMuscleIDs: [6], name: 'Standing Face Pull', image: 'assets/images/shoulders.png'),
      // Biceps
      ExerciseModel(primaryMuscleIDs: [4], secondaryMuscleIDs: [1,6], name: 'Chin-Ups', image: 'assets/images/biceps.png'),
      ExerciseModel(primaryMuscleIDs: [4,6], secondaryMuscleIDs: [], name: 'Barbell Curl', image: 'assets/images/biceps.png'),
      ExerciseModel(primaryMuscleIDs: [4,6], secondaryMuscleIDs: [], name: 'Dumbbell Curl', image: 'assets/images/biceps.png'),
      // Triceps
      ExerciseModel(primaryMuscleIDs: [5], secondaryMuscleIDs: [2,3,6], name: 'Parallel Bar Dips', image: 'assets/images/triceps.png'),
      ExerciseModel(primaryMuscleIDs: [5], secondaryMuscleIDs: [2,3,6], name: 'Push-Down', image: 'assets/images/triceps.png'),
      ExerciseModel(primaryMuscleIDs: [5], secondaryMuscleIDs: [2,3,6], name: 'Rope Press Down', image: 'assets/images/triceps.png'),
      // Forearms
      ExerciseModel(primaryMuscleIDs: [6, 4], secondaryMuscleIDs: [], name: 'Hammer Curl', image: 'assets/images/forearms.png'),
      ExerciseModel(primaryMuscleIDs: [6, 4], secondaryMuscleIDs: [], name: 'Reverse Barbell Curl', image: 'assets/images/forearms.png'),
      // Abdomen
      ExerciseModel(primaryMuscleIDs: [7], secondaryMuscleIDs: [], name: 'Incline Bench Sit-Ups', image: 'assets/images/abdomen.png'),
      ExerciseModel(primaryMuscleIDs: [7], secondaryMuscleIDs: [], name: 'Sit-Ups', image: 'assets/images/abdomen.png'),
      ExerciseModel(primaryMuscleIDs: [7,9], secondaryMuscleIDs: [], name: 'Leg Raise', image: 'assets/images/abdomen.png'),
      ExerciseModel(primaryMuscleIDs: [7,9], secondaryMuscleIDs: [], name: 'Bar Leg Raise', image: 'assets/images/abdomen.png'),
      ExerciseModel(primaryMuscleIDs: [7], secondaryMuscleIDs: [], name: 'Plank', image: 'assets/images/abdomen.png'),
      // Glutes
      ExerciseModel(primaryMuscleIDs: [8,9], secondaryMuscleIDs: [10], name: 'Squat', image: 'assets/images/glutes.png'),
      ExerciseModel(primaryMuscleIDs: [8,9], secondaryMuscleIDs: [], name: 'Hip Thrust', image: 'assets/images/glutes.png'),
      ExerciseModel(primaryMuscleIDs: [8,10], secondaryMuscleIDs: [], name: 'Glute Kickback', image: 'assets/images/glutes.png'),
      // Quadriceps
      ExerciseModel(primaryMuscleIDs: [9,8], secondaryMuscleIDs: [10], name: 'Leg Extension', image: 'assets/images/quadriceps.png'),
      ExerciseModel(primaryMuscleIDs: [9,8], secondaryMuscleIDs: [10], name: 'Dumbbell Lunges', image: 'assets/images/quadriceps.png'),
      ExerciseModel(primaryMuscleIDs: [9,8], secondaryMuscleIDs: [], name: 'Hack Squat', image: 'assets/images/quadriceps.png'),
      // Hamstrings
      ExerciseModel(primaryMuscleIDs: [10,8], secondaryMuscleIDs: [9], name: 'Romanian Deadlift', image: 'assets/images/hamstrings.png'),
      ExerciseModel(primaryMuscleIDs: [10], secondaryMuscleIDs: [8], name: 'Leg Curl', image: 'assets/images/hamstrings.png'),
      ExerciseModel(primaryMuscleIDs: [10,8], secondaryMuscleIDs: [9], name: 'Good Morning', image: 'assets/images/hamstrings.png'),
      // Calves
      ExerciseModel(primaryMuscleIDs: [11], secondaryMuscleIDs: [9,10], name: 'Standing Calf Raise', image: 'assets/images/calves.png'),
      ExerciseModel(primaryMuscleIDs: [11], secondaryMuscleIDs: [9,10], name: 'Seated Calf Raise', image: 'assets/images/calves.png'),
    ];

    for (final exercise in exercises) {
      await db.insert('exercises', exercise.toMap());
    }

    // id: 1, name: 'Pull-Up', image: 'assets/images/back.png'
    // id: 2, name: 'Deadlifts', image: 'assets/images/back.png'
    // id: 3, name: 'Barbell Bent-over Row', image: 'assets/images/back.png'
    // id: 4, name: 'Dumbbell Shrugs', image: 'assets/images/back.png'
    // id: 5, name: 'Back Extensions', image: 'assets/images/back.png'
    // id: 6, name: 'Scapular Pull-Ups', image: 'assets/images/back.png'
    // id: 7, name: 'Push-Ups', image: 'assets/images/chest.png'
    // id: 8, name: 'Bench Press', image: 'assets/images/chest.png'
    // id: 9, name: 'Incline Press', image: 'assets/images/chest.png'
    // id: 10, name: 'Peck Deck Fly', image: 'assets/images/chest.png'
    // id: 11, name: 'Lateral Raise', image: 'assets/images/shoulders.png'
    // id: 12, name: 'Bent-Over Lateral Raise', image: 'assets/images/shoulders.png'
    // id: 13, name: 'Standing Front Press', image: 'assets/images/shoulders.png'
    // id: 14, name: 'Cable Lateral Raise', image: 'assets/images/shoulders.png'
    // id: 15, name: 'Standing Face Pull', image: 'assets/images/shoulders.png'
    // id: 16, name: 'Chin-Ups', image: 'assets/images/biceps.png'
    // id: 17, name: 'Barbell Curl', image: 'assets/images/biceps.png'
    // id: 18, name: 'Dumbbell Curl', image: 'assets/images/biceps.png'
    // id: 19, name: 'Parallel Bar Dips', image: 'assets/images/triceps.png'
    // id: 20, name: 'Push-Down', image: 'assets/images/triceps.png'
    // id: 21, name: 'Rope Press Down', image: 'assets/images/triceps.png'
    // id: 22, name: 'Hammer Curl', image: 'assets/images/forearms.png'
    // id: 23, name: 'Reverse Barbell Curl', image: 'assets/images/forearms.png'
    // id: 24, name: 'Incline Bench Sit-Ups', image: 'assets/images/abdomen.png'
    // id: 25, name: 'Sit-Ups', image: 'assets/images/abdomen.png'
    // id: 26, name: 'Leg Raise', image: 'assets/images/abdomen.png'
    // id: 27, name: 'Bar Leg Raise', image: 'assets/images/abdomen.png'
    // id: 28, name: 'Plank', image: 'assets/images/abdomen.png'
    // id: 29, name: 'Squat', image: 'assets/images/glutes.png'
    // id: 30, name: 'Hip Thrust', image: 'assets/images/glutes.png'
    // id: 31, name: 'Glute Kickback', image: 'assets/images/glutes.png'
    // id: 32, name: 'Leg Extension', image: 'assets/images/quadriceps.png'
    // id: 33, name: 'Dumbbell Lunges', image: 'assets/images/quadriceps.png'
    // id: 34, name: 'Hack Squat', image: 'assets/images/quadriceps.png'
    // id: 35, name: 'Romanian Deadlift', image: 'assets/images/hamstrings.png'
    // id: 36, name: 'Leg Curl', image: 'assets/images/hamstrings.png'
    // id: 37, name: 'Good Morning', image: 'assets/images/hamstrings.png'
    // id: 38, name: 'Standing Calf Raise', image: 'assets/images/calves.png'
    // id: 39, name: 'Seated Calf Raise', image: 'assets/images/calves.png'
  }

  // ====== SETS CRUD ======
  Future<int> insertSet(SetModel set) async {
    final db = await instance.database;
    return await db.insert('sets', set.toMap());
  }

  Future<List<SetModel>> getSetsByExercise(int exerciseId) async {
    final db = await instance.database;
    final result = await db.query(
      'sets',
      where: 'exercise_id = ?',
      whereArgs: [exerciseId],
      orderBy: 'timestamp DESC',
    );
    return result.map((e) => SetModel.fromMap(e)).toList();
  }

  Future<List<SetModel>> getAllSets() async {
    final db = await database;
    final maps = await db.query('sets');
    return maps.map((map) => SetModel.fromMap(map)).toList();
  }

  Future<int> updateSet(SetModel set) async {
    final db = await instance.database;
    return await db.update(
      'sets',
      set.toMap(),
      where: 'id = ?',
      whereArgs: [set.id],
    );
  }

  Future<int> deleteSet(int id) async {
    final db = await instance.database;
    return await db.delete(
      'sets',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> insertSetsBatch(List<SetModel> sets) async {
    final db = await database;
    final batch = db.batch();

    for (final set in sets) {
      batch.insert('sets', set.toMap());
    }

    await batch.commit(noResult: true);
  }

  // ====== MUSCLES ======
  Future<List<MuscleModel>> getAllMuscles() async {
    final db = await instance.database;
    final maps = await db.query('muscles');
    return maps.map((m) => MuscleModel.fromMap(m)).toList();
  }

  List<int> parseMuscleIds(String? csv) {
    if (csv == null || csv.trim().isEmpty) return [];
    return csv
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .map(int.tryParse)
        .whereType<int>()
        .toList();
  }

  Future<List<Map<String, dynamic>>> getMusclesWithExerciseCount() async {
    final db = await instance.database;

    final muscles = await db.query('muscles');
    final exercises = await db.query('exercises');

    final result = muscles.map((m) {
      final muscleId = m['id'] as int;

      int primaryCount = 0;
      int secondaryCount = 0;

      for (final e in exercises) {
        final primary = parseMuscleIds(e['primary_muscle_ids'] as String?);
        final secondary = parseMuscleIds(e['secondary_muscle_ids'] as String?);

        if (primary.contains(muscleId)) primaryCount++;
        if (secondary.contains(muscleId)) secondaryCount++;
      }

      return {
        ...m,
        'primary_count': primaryCount,
        'secondary_count': secondaryCount,
        'exercise_count': primaryCount + secondaryCount,
      };
    }).toList();

    return result;
  }

  // ====== EXERCISES ======
  Future<List<ExerciseModel>> getExercisesByMuscle(int muscleId) async {
    final db = await instance.database;
    final result = await db.query('exercises');
    return result
        .map((e) => ExerciseModel.fromMap(e))
        .where((ex) =>
    ex.primaryMuscleIDs.contains(muscleId) ||
        (ex.secondaryMuscleIDs ?? []).contains(muscleId))
        .toList();
  }

  Future<List<ExerciseModel>> getAllExercises() async {
    final db = await instance.database;
    final result = await db.query('exercises'); // assuming your table is named 'exercises'
    return result.map((map) => ExerciseModel.fromMap(map)).toList();
  }

  Future<int> insertExercise(ExerciseModel exercise) async {
    final db = await instance.database;
    return await db.insert('exercises', exercise.toMap());
  }

  Future<int> updateExercise(ExerciseModel exercise) async {
    final db = await instance.database;
    return await db.update(
      'exercises',
      exercise.toMap(),
      where: 'id = ?',
      whereArgs: [exercise.id],
    );
  }

  Future<ExerciseModel?> getExercise(int id) async {
    final db = await database;
    final rows = await db.query('exercises', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : ExerciseModel.fromMap(rows.first);
  }

  Future<void> updateExerciseDescription(int id, String? description) async {
    final db = await database;
    await db.update('exercises', {'description': description},
        where: 'id = ?', whereArgs: [id]);
  }

  Future<int> deleteExercise(int id) async {
    final db = await instance.database;
    // Remove the exercise's photo/video files from storage first; the rows
    // themselves (sets, media, routine entries) go via ON DELETE CASCADE.
    for (final m in await getMediaForExercise(id)) {
      await _deleteFileQuietly(m.path);
    }
    return await db.delete(
      'exercises',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ====== EXERCISE MEDIA (photos / videos) ======
  Future<List<ExerciseMediaModel>> getMediaForExercise(int exerciseId) async {
    final db = await database;
    final rows = await db.query('exercise_media',
        where: 'exercise_id = ?', whereArgs: [exerciseId], orderBy: 'position, id');
    return rows.map(ExerciseMediaModel.fromMap).toList();
  }

  Future<int> insertMedia(ExerciseMediaModel media) async {
    final db = await database;
    return db.insert('exercise_media', media.toMap()..remove('id'));
  }

  /// Saves a new order: the list position becomes the stored position.
  Future<void> reorderMedia(List<ExerciseMediaModel> ordered) async {
    final db = await database;
    final batch = db.batch();
    for (var i = 0; i < ordered.length; i++) {
      batch.update('exercise_media', {'position': i},
          where: 'id = ?', whereArgs: [ordered[i].id]);
    }
    await batch.commit(noResult: true);
  }

  Future<void> deleteMedia(ExerciseMediaModel media) async {
    final db = await database;
    await db.delete('exercise_media', where: 'id = ?', whereArgs: [media.id]);
    await _deleteFileQuietly(media.path);
  }

  Future<void> _deleteFileQuietly(String path) async {
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (_) {
      // A missing file is not worth crashing over.
    }
  }

  // ====== ROUTINES ======
  Future<List<Map<String, dynamic>>> getRoutinesWithCounts() async {
    final db = await database;
    return db.rawQuery('''
      SELECT r.*, COUNT(re.id) AS exercise_count
      FROM routines r
      LEFT JOIN routine_exercises re ON re.routine_id = r.id
      GROUP BY r.id
      ORDER BY r.name COLLATE NOCASE
    ''');
  }

  Future<RoutineModel?> getRoutine(int id) async {
    final db = await database;
    final rows = await db.query('routines', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : RoutineModel.fromMap(rows.first);
  }

  Future<int> insertRoutine(RoutineModel routine) async {
    final db = await database;
    return db.insert('routines', routine.toMap()..remove('id'));
  }

  Future<void> updateRoutine(RoutineModel routine) async {
    final db = await database;
    await db.update('routines', routine.toMap(), where: 'id = ?', whereArgs: [routine.id]);
  }

  Future<void> deleteRoutine(int id) async {
    final db = await database;
    await db.delete('routines', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<RoutineExerciseModel>> getRoutineExercises(int routineId) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT re.*, e.name AS exercise_name, e.image AS exercise_image
      FROM routine_exercises re
      JOIN exercises e ON e.id = re.exercise_id
      WHERE re.routine_id = ?
      ORDER BY re.position, re.id
    ''', [routineId]);
    return rows.map(RoutineExerciseModel.fromMap).toList();
  }

  Future<void> addExercisesToRoutine(int routineId, List<int> exerciseIds) async {
    final db = await database;
    final maxRow = await db.rawQuery(
        'SELECT MAX(position) AS m FROM routine_exercises WHERE routine_id = ?', [routineId]);
    var next = ((maxRow.first['m'] as int?) ?? -1) + 1;
    final batch = db.batch();
    for (final id in exerciseIds) {
      batch.insert('routine_exercises',
          RoutineExerciseModel(routineId: routineId, exerciseId: id, position: next++)
              .toMap()
            ..remove('id'));
    }
    await batch.commit(noResult: true);
  }

  Future<void> updateRoutineExercise(RoutineExerciseModel item) async {
    final db = await database;
    final map = item.toMap();
    await db.update('routine_exercises', map, where: 'id = ?', whereArgs: [item.id]);
  }

  Future<void> reorderRoutineExercises(List<RoutineExerciseModel> ordered) async {
    final db = await database;
    final batch = db.batch();
    for (var i = 0; i < ordered.length; i++) {
      batch.update('routine_exercises', {'position': i},
          where: 'id = ?', whereArgs: [ordered[i].id]);
    }
    await batch.commit(noResult: true);
  }

  Future<void> deleteRoutineExercise(int id) async {
    final db = await database;
    await db.delete('routine_exercises', where: 'id = ?', whereArgs: [id]);
  }

  /// How many sets were logged today for each of the given exercises.
  Future<Map<int, int>> getTodaySetCounts(List<int> exerciseIds) async {
    if (exerciseIds.isEmpty) return {};
    final db = await database;
    final now = DateTime.now();
    // Timestamps are stored as local ISO-8601 strings, so comparing strings
    // against today's midnight works.
    final midnight = DateTime(now.year, now.month, now.day).toIso8601String();
    final placeholders = List.filled(exerciseIds.length, '?').join(',');
    final rows = await db.rawQuery('''
      SELECT exercise_id, COUNT(*) AS c FROM sets
      WHERE timestamp >= ? AND exercise_id IN ($placeholders)
      GROUP BY exercise_id
    ''', [midnight, ...exerciseIds]);
    return {for (final r in rows) r['exercise_id'] as int: r['c'] as int};
  }

  // ====== CLOSE DATABASE ======
  Future<void> close() async {
    final db = _database;
    if (db != null) await db.close();
  }
}
