import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_tables.dart';
import '../../models/classroom.dart';
import '../../models/course.dart';
import '../../models/generation_history.dart';
import '../../models/schedule_config.dart';
import '../../models/scheduling_result.dart';
import '../../models/section.dart';
import '../../models/teacher.dart';
import '../../models/timetable_entry.dart';

class SchedulingRepository {
  final AppDatabase _appDb;

  const SchedulingRepository(this._appDb);

  Database get _db => _appDb.db;

  // ---------------- TEACHERS ----------------

  Future<List<Teacher>> getTeachers() async {
    final teacherRows = await _db.query(
      DbTables.teachers,
      orderBy: 'name COLLATE NOCASE ASC',
    );
    final availRows = await _db.query(DbTables.teacherAvailability);

    final byTeacher = <String, List<TeacherAvailability>>{};
    for (final row in availRows) {
      final item = TeacherAvailability.fromMap(row);
      byTeacher.putIfAbsent(item.teacherId, () => []).add(item);
    }

    return teacherRows
        .map(
          (row) => Teacher.fromMap(
            row,
            availability: byTeacher[row['id'] as String] ?? const [],
          ),
        )
        .toList();
  }

  Future<void> saveTeacher(Teacher teacher) async {
    await _db.transaction((txn) async {
      await txn.insert(
        DbTables.teachers,
        teacher.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.delete(
        DbTables.teacherAvailability,
        where: 'teacher_id = ?',
        whereArgs: [teacher.id],
      );
      for (final slot in teacher.availability) {
        await txn.insert(
          DbTables.teacherAvailability,
          slot.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<void> deleteTeacher(String id) async {
    await _db.transaction((txn) async {
      await txn.delete(
        DbTables.timetableEntries,
        where: 'teacher_id = ?',
        whereArgs: [id],
      );
      await txn.delete(DbTables.teachers, where: 'id = ?', whereArgs: [id]);
    });
  }

  // ---------------- COURSES ----------------

  Future<List<Course>> getCourses() async {
    final rows = await _db.query(
      DbTables.courses,
      orderBy: 'code COLLATE NOCASE ASC',
    );
    return rows.map(Course.fromMap).toList();
  }

  Future<void> saveCourse(Course course) async {
    await _db.insert(
      DbTables.courses,
      course.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteCourse(String id) async {
    await _db.transaction((txn) async {
      await txn.delete(
        DbTables.timetableEntries,
        where: 'course_id = ?',
        whereArgs: [id],
      );
      await txn.delete(DbTables.courses, where: 'id = ?', whereArgs: [id]);
    });
  }

  // ---------------- SECTIONS ----------------

  Future<List<StudentSection>> getSections() async {
    final rows = await _db.query(
      DbTables.sections,
      orderBy: 'code COLLATE NOCASE ASC',
    );
    return rows.map(StudentSection.fromMap).toList();
  }

  Future<void> saveSection(StudentSection section) async {
    await _db.insert(
      DbTables.sections,
      section.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteSection(String id) async {
    await _db.transaction((txn) async {
      await txn.delete(
        DbTables.timetableEntries,
        where: 'section_id = ?',
        whereArgs: [id],
      );
      await txn.delete(DbTables.sections, where: 'id = ?', whereArgs: [id]);
    });
  }

  // ---------------- CLASSROOMS ----------------

  Future<List<Classroom>> getClassrooms() async {
    final rows = await _db.query(
      DbTables.classrooms,
      orderBy: 'code COLLATE NOCASE ASC',
    );
    return rows.map(Classroom.fromMap).toList();
  }

  Future<void> saveClassroom(Classroom classroom) async {
    await _db.insert(
      DbTables.classrooms,
      classroom.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteClassroom(String id) async {
    await _db.transaction((txn) async {
      await txn.delete(
        DbTables.timetableEntries,
        where: 'classroom_id = ?',
        whereArgs: [id],
      );
      await txn.delete(DbTables.classrooms, where: 'id = ?', whereArgs: [id]);
    });
  }

  // ---------------- COURSE REQUIREMENTS ----------------

  Future<List<CourseRequirement>> getCourseRequirements() async {
    final rows = await _db.query(DbTables.courseRequirements);
    return rows.map(CourseRequirement.fromMap).toList();
  }

  Future<void> saveCourseRequirement(CourseRequirement req) async {
    await _db.insert(
      DbTables.courseRequirements,
      req.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteCourseRequirement(String id) async {
    await _db.delete(
      DbTables.courseRequirements,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ---------------- SETTINGS & CONFIG ----------------

  Future<ScheduleConfig> getScheduleConfig() async {
    final rows = await _db.query(
      DbTables.appSettings,
      where: 'key = ?',
      whereArgs: [DbTables.settingConfigKey],
      limit: 1,
    );
    if (rows.isEmpty) return ScheduleConfig.defaults();
    try {
      return ScheduleConfig.fromJsonString(rows.first['value'] as String);
    } catch (_) {
      return ScheduleConfig.defaults();
    }
  }

  Future<void> saveScheduleConfig(ScheduleConfig config) async {
    await _db.insert(DbTables.appSettings, {
      'key': DbTables.settingConfigKey,
      'value': config.toJsonString(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<String?> getActiveGenerationId() async {
    final rows = await _db.query(
      DbTables.appSettings,
      where: 'key = ?',
      whereArgs: [DbTables.settingActiveGenerationKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final val = rows.first['value'] as String;
    return val.isEmpty ? null : val;
  }

  Future<void> setActiveGenerationId(String? id) async {
    if (id == null || id.isEmpty) {
      await _db.delete(
        DbTables.appSettings,
        where: 'key = ?',
        whereArgs: [DbTables.settingActiveGenerationKey],
      );
      return;
    }
    await _db.insert(DbTables.appSettings, {
      'key': DbTables.settingActiveGenerationKey,
      'value': id,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ---------------- GENERATIONS & TIMETABLE ----------------

  Future<GenerationHistoryItem> saveGenerationResult(
    SchedulingResult result, {
    String? notes,
  }) async {
    final historyItem = GenerationHistoryItem.fromResult(result, notes: notes);

    await _db.transaction((txn) async {
      await txn.insert(
        DbTables.generationHistory,
        historyItem.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.delete(
        DbTables.timetableEntries,
        where: 'generation_id = ?',
        whereArgs: [result.generationId],
      );
      for (final entry in result.entries) {
        await txn.insert(
          DbTables.timetableEntries,
          entry.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await txn.insert(DbTables.appSettings, {
        'key': DbTables.settingActiveGenerationKey,
        'value': result.generationId,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });

    return historyItem;
  }

  Future<List<GenerationHistoryItem>> getGenerationHistory() async {
    final rows = await _db.query(
      DbTables.generationHistory,
      orderBy: 'created_at DESC',
    );
    return rows.map(GenerationHistoryItem.fromMap).toList();
  }

  Future<List<TimetableEntry>> getTimetableEntries(String generationId) async {
    final rows = await _db.query(
      DbTables.timetableEntries,
      where: 'generation_id = ?',
      whereArgs: [generationId],
      orderBy: 'day ASC, start_slot_index ASC',
    );
    return rows.map(TimetableEntry.fromMap).toList();
  }

  Future<void> deleteGeneration(String generationId) async {
    await _db.transaction((txn) async {
      await txn.delete(
        DbTables.generationHistory,
        where: 'id = ?',
        whereArgs: [generationId],
      );
      final active = await txn.query(
        DbTables.appSettings,
        where: 'key = ? AND value = ?',
        whereArgs: [DbTables.settingActiveGenerationKey, generationId],
      );
      if (active.isNotEmpty) {
        await txn.delete(
          DbTables.appSettings,
          where: 'key = ?',
          whereArgs: [DbTables.settingActiveGenerationKey],
        );
      }
    });
  }

  Future<void> resetToSampleData() => _appDb.resetToSampleData();
}
