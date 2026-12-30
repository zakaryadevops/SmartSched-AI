import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'database_tables.dart';
import 'sample_data.dart';

class AppDatabase {
  AppDatabase._(this._db);

  static AppDatabase? _instance;
  final Database _db;

  Database get db => _db;

  static Future<AppDatabase> instance() async {
    if (_instance != null) return _instance!;
    _initPlatformFactory();

    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, 'smart_sched_ai.db');
    final database = await openDatabase(
      fullPath,
      version: 1,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await _createSchema(db);
        await _seedIfNeeded(db);
      },
      onOpen: (db) async {
        await _seedIfNeeded(db);
      },
    );

    _instance = AppDatabase._(database);
    return _instance!;
  }

  /// Opens an isolated database (e.g., `inMemoryDatabasePath`) for tests.
  static Future<AppDatabase> openForTesting({
    String path = inMemoryDatabasePath,
    bool seedSampleData = false,
  }) async {
    _initPlatformFactory();
    final database = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        singleInstance: false,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
          await _createSchema(db);
          if (seedSampleData) {
            await _seedIfNeeded(db);
          }
        },
        onOpen: (db) async {
          if (seedSampleData) {
            await _seedIfNeeded(db);
          }
        },
      ),
    );
    return AppDatabase._(database);
  }

  static void _initPlatformFactory() {
    if (kIsWeb) return;
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
  }

  static Future<void> _createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE ${DbTables.teachers} (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        department TEXT NOT NULL,
        email TEXT NOT NULL,
        max_daily_hours INTEGER NOT NULL,
        max_weekly_hours INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE ${DbTables.teacherAvailability} (
        id TEXT PRIMARY KEY,
        teacher_id TEXT NOT NULL,
        day TEXT NOT NULL,
        slot_index INTEGER NOT NULL,
        is_available INTEGER NOT NULL DEFAULT 1,
        UNIQUE(teacher_id, day, slot_index),
        FOREIGN KEY (teacher_id) REFERENCES ${DbTables.teachers}(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE ${DbTables.courses} (
        id TEXT PRIMARY KEY,
        code TEXT NOT NULL UNIQUE,
        name TEXT NOT NULL,
        default_teacher_id TEXT,
        credit_hours INTEGER NOT NULL,
        duration_slots INTEGER NOT NULL DEFAULT 1,
        is_lab INTEGER NOT NULL DEFAULT 0,
        color_value INTEGER NOT NULL DEFAULT 4280175791,
        FOREIGN KEY (default_teacher_id) REFERENCES ${DbTables.teachers}(id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE ${DbTables.sections} (
        id TEXT PRIMARY KEY,
        code TEXT NOT NULL UNIQUE,
        name TEXT NOT NULL,
        program TEXT NOT NULL,
        semester INTEGER NOT NULL,
        student_count INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE ${DbTables.classrooms} (
        id TEXT PRIMARY KEY,
        code TEXT NOT NULL UNIQUE,
        name TEXT NOT NULL,
        building TEXT NOT NULL,
        capacity INTEGER NOT NULL,
        type TEXT NOT NULL,
        unavailable_slots TEXT NOT NULL DEFAULT '[]'
      )
    ''');

    await db.execute('''
      CREATE TABLE ${DbTables.courseRequirements} (
        id TEXT PRIMARY KEY,
        course_id TEXT NOT NULL,
        section_id TEXT NOT NULL,
        teacher_id TEXT NOT NULL,
        weekly_lectures INTEGER NOT NULL,
        duration_slots INTEGER NOT NULL DEFAULT 1,
        UNIQUE(course_id, section_id, teacher_id),
        FOREIGN KEY (course_id) REFERENCES ${DbTables.courses}(id) ON DELETE CASCADE,
        FOREIGN KEY (section_id) REFERENCES ${DbTables.sections}(id) ON DELETE CASCADE,
        FOREIGN KEY (teacher_id) REFERENCES ${DbTables.teachers}(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE ${DbTables.generationHistory} (
        id TEXT PRIMARY KEY,
        created_at TEXT NOT NULL,
        label TEXT NOT NULL,
        is_complete INTEGER NOT NULL,
        required_lectures INTEGER NOT NULL,
        scheduled_lectures INTEGER NOT NULL,
        conflict_count INTEGER NOT NULL,
        fitness_score REAL NOT NULL,
        initial_fitness_score REAL NOT NULL,
        total_penalty REAL NOT NULL,
        visited_nodes INTEGER NOT NULL,
        backtracks INTEGER NOT NULL,
        iterations INTEGER NOT NULL,
        elapsed_ms INTEGER NOT NULL,
        termination_reason TEXT NOT NULL,
        notes TEXT NOT NULL DEFAULT '',
        ai_summary TEXT,
        weights_json TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE ${DbTables.timetableEntries} (
        id TEXT PRIMARY KEY,
        generation_id TEXT NOT NULL,
        course_id TEXT NOT NULL,
        teacher_id TEXT NOT NULL,
        section_id TEXT NOT NULL,
        classroom_id TEXT NOT NULL,
        day TEXT NOT NULL,
        start_slot_index INTEGER NOT NULL,
        duration_slots INTEGER NOT NULL DEFAULT 1,
        lecture_number INTEGER NOT NULL DEFAULT 1,
        is_lab INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (generation_id) REFERENCES ${DbTables.generationHistory}(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE ${DbTables.appSettings} (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_tt_gen ON ${DbTables.timetableEntries}(generation_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_ta_teacher ON ${DbTables.teacherAvailability}(teacher_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_req_section ON ${DbTables.courseRequirements}(section_id)',
    );
  }

  /// Inserts initial university sample dataset ONLY once on first launch.
  /// Never overwrites existing user data on restart.
  static Future<void> _seedIfNeeded(Database db) async {
    final existing = await db.query(
      DbTables.appSettings,
      where: 'key = ?',
      whereArgs: [DbTables.settingSeededKey],
      limit: 1,
    );
    if (existing.isNotEmpty) return;

    await insertSampleData(db, replaceExisting: false);
  }

  static Future<void> insertSampleData(
    Database db, {
    required bool replaceExisting,
  }) async {
    final sample = SampleUniversityData.build();

    await db.transaction((txn) async {
      if (replaceExisting) {
        await txn.delete(DbTables.timetableEntries);
        await txn.delete(DbTables.generationHistory);
        await txn.delete(DbTables.courseRequirements);
        await txn.delete(DbTables.teacherAvailability);
        await txn.delete(DbTables.courses);
        await txn.delete(DbTables.sections);
        await txn.delete(DbTables.classrooms);
        await txn.delete(DbTables.teachers);
        await txn.delete(
          DbTables.appSettings,
          where: 'key = ?',
          whereArgs: [DbTables.settingActiveGenerationKey],
        );
      }

      for (final teacher in sample.teachers) {
        await txn.insert(
          DbTables.teachers,
          teacher.toMap(),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        for (final slot in teacher.availability) {
          await txn.insert(
            DbTables.teacherAvailability,
            slot.toMap(),
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }
      }

      for (final section in sample.sections) {
        await txn.insert(
          DbTables.sections,
          section.toMap(),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }

      for (final room in sample.classrooms) {
        await txn.insert(
          DbTables.classrooms,
          room.toMap(),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }

      for (final course in sample.courses) {
        await txn.insert(
          DbTables.courses,
          course.toMap(),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }

      for (final req in sample.requirements) {
        await txn.insert(
          DbTables.courseRequirements,
          req.toMap(),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }

      await txn.insert(
        DbTables.appSettings,
        {
          'key': DbTables.settingConfigKey,
          'value': sample.config.toJsonString(),
        },
        conflictAlgorithm: replaceExisting
            ? ConflictAlgorithm.replace
            : ConflictAlgorithm.ignore,
      );

      await txn.insert(DbTables.appSettings, {
        'key': DbTables.settingSeededKey,
        'value': '1',
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  Future<void> resetToSampleData() =>
      insertSampleData(_db, replaceExisting: true);

  Future<void> close() => _db.close();
}
