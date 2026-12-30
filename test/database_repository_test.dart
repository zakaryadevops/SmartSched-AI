import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:smart_sched_ai/core/database/app_database.dart';
import 'package:smart_sched_ai/features/models/classroom.dart';
import 'package:smart_sched_ai/features/models/course.dart';
import 'package:smart_sched_ai/features/models/section.dart';
import 'package:smart_sched_ai/features/models/teacher.dart';
import 'package:smart_sched_ai/features/scheduling/data/scheduling_repository.dart';
import 'package:smart_sched_ai/features/scheduling/engine/scheduling_coordinator.dart';
import 'package:smart_sched_ai/features/scheduling/engine/scheduling_models.dart';

void main() {
  group('SQLite Database CRUD & Persistence', () {
    test(
      'seeds sample data on first launch and supports CRUD transactions',
      () async {
        final db = await AppDatabase.openForTesting(seedSampleData: true);
        final repo = SchedulingRepository(db);

        final teachers = await repo.getTeachers();
        final courses = await repo.getCourses();
        final sections = await repo.getSections();
        final classrooms = await repo.getClassrooms();
        final requirements = await repo.getCourseRequirements();

        expect(teachers.length, greaterThanOrEqualTo(8));
        expect(courses.length, greaterThanOrEqualTo(8));
        expect(sections.length, greaterThanOrEqualTo(3));
        expect(classrooms.length, greaterThanOrEqualTo(5));
        expect(requirements, isNotEmpty);

        // Create & update Teacher with availability
        const newTeacher = Teacher(
          id: 't_test_crud',
          name: 'Dr. CRUD Test',
          department: 'SE',
          email: 'crud@test.edu',
          maxDailyHours: 3,
          maxWeeklyHours: 10,
          availability: [
            TeacherAvailability(
              id: 'ta_crud_1',
              teacherId: 't_test_crud',
              day: 'Monday',
              slotIndex: 0,
              isAvailable: false,
            ),
          ],
        );
        await repo.saveTeacher(newTeacher);
        final reloadedTeachers = await repo.getTeachers();
        final loaded = reloadedTeachers.firstWhere(
          (t) => t.id == 't_test_crud',
        );
        expect(loaded.name, equals('Dr. CRUD Test'));
        expect(loaded.isAvailableAt('Monday', 0), isFalse);

        // Create Course, Section, Classroom
        const course = Course(
          id: 'c_crud',
          code: 'CS-999',
          name: 'Testing Systems',
          defaultTeacherId: 't_test_crud',
          creditHours: 3,
        );
        await repo.saveCourse(course);
        expect((await repo.getCourses()).any((c) => c.id == 'c_crud'), isTrue);

        const section = StudentSection(
          id: 's_crud',
          code: 'BSCS-9Z',
          name: 'Test Section',
          program: 'BSCS',
          semester: 8,
          studentCount: 25,
        );
        await repo.saveSection(section);
        expect((await repo.getSections()).any((s) => s.id == 's_crud'), isTrue);

        const room = Classroom(
          id: 'rm_crud',
          code: 'R-999',
          name: 'Test Room',
          capacity: 30,
          type: ClassroomType.lecture,
        );
        await repo.saveClassroom(room);
        expect(
          (await repo.getClassrooms()).any((r) => r.id == 'rm_crud'),
          isTrue,
        );

        // Generate, save, and retrieve timetable entries
        final config = await repo.getScheduleConfig();
        final input = SchedulingInput(
          teachers: await repo.getTeachers(),
          courses: await repo.getCourses(),
          sections: await repo.getSections(),
          classrooms: await repo.getClassrooms(),
          requirements: await repo.getCourseRequirements(),
          config: config,
        );
        final result = const SchedulingCoordinator().runPipeline(
          SchedulingPipelineRequest(input: input),
        );
        expect(result.isComplete, isTrue);

        await repo.saveGenerationResult(result);
        final history = await repo.getGenerationHistory();
        expect(history.length, equals(1));
        expect(await repo.getActiveGenerationId(), equals(result.generationId));

        final persistedEntries = await repo.getTimetableEntries(
          result.generationId,
        );
        expect(persistedEntries.length, equals(result.entries.length));

        // Delete CRUD records cleanly
        await repo.deleteGeneration(result.generationId);
        expect(await repo.getGenerationHistory(), isEmpty);
        expect(await repo.getActiveGenerationId(), isNull);

        await repo.deleteClassroom('rm_crud');
        await repo.deleteSection('s_crud');
        await repo.deleteCourse('c_crud');
        await repo.deleteTeacher('t_test_crud');
        expect(
          (await repo.getTeachers()).any((t) => t.id == 't_test_crud'),
          isFalse,
        );

        await db.close();
      },
    );

    test(
      'reopening persisted database never overwrites user changes',
      () async {
        final tempDir = await Directory.systemTemp.createTemp(
          'smart_sched_test_',
        );
        final dbPath = p.join(tempDir.path, 'restart_test.db');

        try {
          final db1 = await AppDatabase.openForTesting(
            path: dbPath,
            seedSampleData: true,
          );
          final repo1 = SchedulingRepository(db1);
          final originalCount = (await repo1.getTeachers()).length;
          await repo1.saveTeacher(
            const Teacher(
              id: 't_persist',
              name: 'Prof. Persisted',
              department: 'AI',
              email: 'persist@test.edu',
              maxDailyHours: 4,
              maxWeeklyHours: 12,
            ),
          );
          await db1.close();

          // Simulate app restart against same SQLite file.
          final db2 = await AppDatabase.openForTesting(
            path: dbPath,
            seedSampleData: true,
          );
          final repo2 = SchedulingRepository(db2);
          final reloaded = await repo2.getTeachers();
          expect(reloaded.length, equals(originalCount + 1));
          expect(reloaded.any((t) => t.id == 't_persist'), isTrue);
          await db2.close();
        } finally {
          if (await tempDir.exists()) {
            await tempDir.delete(recursive: true);
          }
        }
      },
    );
  });
}
