import 'package:flutter_test/flutter_test.dart';
import 'package:smart_sched_ai/core/database/sample_data.dart';
import 'package:smart_sched_ai/features/models/classroom.dart';
import 'package:smart_sched_ai/features/models/course.dart';
import 'package:smart_sched_ai/features/models/schedule_config.dart';
import 'package:smart_sched_ai/features/models/scheduling_result.dart';
import 'package:smart_sched_ai/features/models/section.dart';
import 'package:smart_sched_ai/features/models/teacher.dart';
import 'package:smart_sched_ai/features/models/timetable_entry.dart';
import 'package:smart_sched_ai/features/scheduling/engine/adaptive_ai_engine.dart';
import 'package:smart_sched_ai/features/scheduling/engine/backtracking_scheduler.dart';
import 'package:smart_sched_ai/features/scheduling/engine/constraint_validator.dart';
import 'package:smart_sched_ai/features/scheduling/engine/optimization_engine.dart';
import 'package:smart_sched_ai/features/scheduling/engine/scheduling_coordinator.dart';
import 'package:smart_sched_ai/features/scheduling/engine/scheduling_models.dart';

void main() {
  ScheduleConfig simpleConfig() {
    return const ScheduleConfig(
      workingDays: ['Monday', 'Tuesday', 'Wednesday'],
      timeSlots: [
        TimeSlotConfig(slotIndex: 0, startTime: '08:30', endTime: '09:30'),
        TimeSlotConfig(slotIndex: 1, startTime: '09:30', endTime: '10:30'),
        TimeSlotConfig(
          slotIndex: 2,
          startTime: '10:30',
          endTime: '11:00',
          isBreak: true,
          breakLabel: 'Break',
        ),
        TimeSlotConfig(slotIndex: 3, startTime: '11:00', endTime: '12:00'),
        TimeSlotConfig(slotIndex: 4, startTime: '12:00', endTime: '13:00'),
      ],
      maxConsecutiveLectures: 2,
      maxBacktrackIterations: 20000,
      maxOptimizationIterations: 200,
      timeLimitMs: 4000,
    );
  }

  group('Hard Constraint Validator', () {
    test('detects teacher overlap', () {
      final input = SchedulingInput(
        teachers: const [
          Teacher(
            id: 't1',
            name: 'T1',
            department: 'CS',
            email: '',
            maxDailyHours: 4,
            maxWeeklyHours: 10,
          ),
        ],
        courses: const [
          Course(id: 'c1', code: 'CS1', name: 'C1', creditHours: 3),
          Course(id: 'c2', code: 'CS2', name: 'C2', creditHours: 3),
        ],
        sections: const [
          StudentSection(
            id: 's1',
            code: 'S1',
            name: 'Sec 1',
            program: 'BSCS',
            semester: 1,
            studentCount: 30,
          ),
          StudentSection(
            id: 's2',
            code: 'S2',
            name: 'Sec 2',
            program: 'BSCS',
            semester: 2,
            studentCount: 30,
          ),
        ],
        classrooms: const [
          Classroom(
            id: 'r1',
            code: 'R1',
            name: 'Room 1',
            capacity: 40,
            type: ClassroomType.lecture,
          ),
          Classroom(
            id: 'r2',
            code: 'R2',
            name: 'Room 2',
            capacity: 40,
            type: ClassroomType.lecture,
          ),
        ],
        requirements: const [
          CourseRequirement(
            id: 'req1',
            courseId: 'c1',
            sectionId: 's1',
            teacherId: 't1',
            weeklyLectures: 1,
          ),
          CourseRequirement(
            id: 'req2',
            courseId: 'c2',
            sectionId: 's2',
            teacherId: 't1',
            weeklyLectures: 1,
          ),
        ],
        config: simpleConfig(),
      );

      final report = ConstraintValidator.validateTimetable(
        input: input,
        entries: const [
          TimetableEntry(
            id: 'e1',
            generationId: 'g1',
            courseId: 'c1',
            teacherId: 't1',
            sectionId: 's1',
            classroomId: 'r1',
            day: 'Monday',
            startSlotIndex: 0,
          ),
          TimetableEntry(
            id: 'e2',
            generationId: 'g1',
            courseId: 'c2',
            teacherId: 't1',
            sectionId: 's2',
            classroomId: 'r2',
            day: 'Monday',
            startSlotIndex: 0,
          ),
        ],
      );

      expect(report.isValid, isFalse);
      expect(
        report.violations.any(
          (v) => v.type == HardConstraintType.teacherOverlap,
        ),
        isTrue,
      );
    });

    test('detects classroom overlap', () {
      final input = SchedulingInput(
        teachers: const [
          Teacher(
            id: 't1',
            name: 'T1',
            department: 'CS',
            email: '',
            maxDailyHours: 4,
            maxWeeklyHours: 10,
          ),
          Teacher(
            id: 't2',
            name: 'T2',
            department: 'CS',
            email: '',
            maxDailyHours: 4,
            maxWeeklyHours: 10,
          ),
        ],
        courses: const [
          Course(id: 'c1', code: 'CS1', name: 'C1', creditHours: 3),
          Course(id: 'c2', code: 'CS2', name: 'C2', creditHours: 3),
        ],
        sections: const [
          StudentSection(
            id: 's1',
            code: 'S1',
            name: 'Sec 1',
            program: 'BSCS',
            semester: 1,
            studentCount: 30,
          ),
          StudentSection(
            id: 's2',
            code: 'S2',
            name: 'Sec 2',
            program: 'BSCS',
            semester: 2,
            studentCount: 30,
          ),
        ],
        classrooms: const [
          Classroom(
            id: 'r1',
            code: 'R1',
            name: 'Room 1',
            capacity: 40,
            type: ClassroomType.lecture,
          ),
        ],
        requirements: const [
          CourseRequirement(
            id: 'req1',
            courseId: 'c1',
            sectionId: 's1',
            teacherId: 't1',
            weeklyLectures: 1,
          ),
          CourseRequirement(
            id: 'req2',
            courseId: 'c2',
            sectionId: 's2',
            teacherId: 't2',
            weeklyLectures: 1,
          ),
        ],
        config: simpleConfig(),
      );

      final report = ConstraintValidator.validateTimetable(
        input: input,
        entries: const [
          TimetableEntry(
            id: 'e1',
            generationId: 'g1',
            courseId: 'c1',
            teacherId: 't1',
            sectionId: 's1',
            classroomId: 'r1',
            day: 'Monday',
            startSlotIndex: 0,
            durationSlots: 2,
          ),
          TimetableEntry(
            id: 'e2',
            generationId: 'g1',
            courseId: 'c2',
            teacherId: 't2',
            sectionId: 's2',
            classroomId: 'r1',
            day: 'Monday',
            startSlotIndex: 1,
            durationSlots: 1,
          ),
        ],
      );

      expect(
        report.violations.any(
          (v) => v.type == HardConstraintType.classroomOverlap,
        ),
        isTrue,
      );
    });

    test('detects section overlap', () {
      final input = SchedulingInput(
        teachers: const [
          Teacher(
            id: 't1',
            name: 'T1',
            department: 'CS',
            email: '',
            maxDailyHours: 4,
            maxWeeklyHours: 10,
          ),
          Teacher(
            id: 't2',
            name: 'T2',
            department: 'CS',
            email: '',
            maxDailyHours: 4,
            maxWeeklyHours: 10,
          ),
        ],
        courses: const [
          Course(id: 'c1', code: 'CS1', name: 'C1', creditHours: 3),
          Course(id: 'c2', code: 'CS2', name: 'C2', creditHours: 3),
        ],
        sections: const [
          StudentSection(
            id: 's1',
            code: 'S1',
            name: 'Sec 1',
            program: 'BSCS',
            semester: 1,
            studentCount: 30,
          ),
        ],
        classrooms: const [
          Classroom(
            id: 'r1',
            code: 'R1',
            name: 'Room 1',
            capacity: 40,
            type: ClassroomType.lecture,
          ),
          Classroom(
            id: 'r2',
            code: 'R2',
            name: 'Room 2',
            capacity: 40,
            type: ClassroomType.lecture,
          ),
        ],
        requirements: const [
          CourseRequirement(
            id: 'req1',
            courseId: 'c1',
            sectionId: 's1',
            teacherId: 't1',
            weeklyLectures: 1,
          ),
          CourseRequirement(
            id: 'req2',
            courseId: 'c2',
            sectionId: 's1',
            teacherId: 't2',
            weeklyLectures: 1,
          ),
        ],
        config: simpleConfig(),
      );

      final report = ConstraintValidator.validateTimetable(
        input: input,
        entries: const [
          TimetableEntry(
            id: 'e1',
            generationId: 'g1',
            courseId: 'c1',
            teacherId: 't1',
            sectionId: 's1',
            classroomId: 'r1',
            day: 'Tuesday',
            startSlotIndex: 3,
          ),
          TimetableEntry(
            id: 'e2',
            generationId: 'g1',
            courseId: 'c2',
            teacherId: 't2',
            sectionId: 's1',
            classroomId: 'r2',
            day: 'Tuesday',
            startSlotIndex: 3,
          ),
        ],
      );

      expect(
        report.violations.any(
          (v) => v.type == HardConstraintType.sectionOverlap,
        ),
        isTrue,
      );
    });

    test('detects insufficient room capacity', () {
      final input = SchedulingInput(
        teachers: const [
          Teacher(
            id: 't1',
            name: 'T1',
            department: 'CS',
            email: '',
            maxDailyHours: 4,
            maxWeeklyHours: 10,
          ),
        ],
        courses: const [
          Course(id: 'c1', code: 'CS1', name: 'C1', creditHours: 3),
        ],
        sections: const [
          StudentSection(
            id: 's1',
            code: 'S1',
            name: 'Sec 1',
            program: 'BSCS',
            semester: 1,
            studentCount: 55,
          ),
        ],
        classrooms: const [
          Classroom(
            id: 'r1',
            code: 'R1',
            name: 'Small Room',
            capacity: 30,
            type: ClassroomType.lecture,
          ),
        ],
        requirements: const [
          CourseRequirement(
            id: 'req1',
            courseId: 'c1',
            sectionId: 's1',
            teacherId: 't1',
            weeklyLectures: 1,
          ),
        ],
        config: simpleConfig(),
      );

      final report = ConstraintValidator.validateTimetable(
        input: input,
        entries: const [
          TimetableEntry(
            id: 'e1',
            generationId: 'g1',
            courseId: 'c1',
            teacherId: 't1',
            sectionId: 's1',
            classroomId: 'r1',
            day: 'Monday',
            startSlotIndex: 0,
          ),
        ],
      );

      expect(
        report.violations.any(
          (v) => v.type == HardConstraintType.classroomCapacity,
        ),
        isTrue,
      );
    });

    test('detects teacher availability violations', () {
      final input = SchedulingInput(
        teachers: const [
          Teacher(
            id: 't1',
            name: 'T1',
            department: 'CS',
            email: '',
            maxDailyHours: 4,
            maxWeeklyHours: 10,
            availability: [
              TeacherAvailability(
                id: 'ta1',
                teacherId: 't1',
                day: 'Monday',
                slotIndex: 0,
                isAvailable: false,
              ),
            ],
          ),
        ],
        courses: const [
          Course(id: 'c1', code: 'CS1', name: 'C1', creditHours: 3),
        ],
        sections: const [
          StudentSection(
            id: 's1',
            code: 'S1',
            name: 'Sec 1',
            program: 'BSCS',
            semester: 1,
            studentCount: 25,
          ),
        ],
        classrooms: const [
          Classroom(
            id: 'r1',
            code: 'R1',
            name: 'Room 1',
            capacity: 40,
            type: ClassroomType.lecture,
          ),
        ],
        requirements: const [
          CourseRequirement(
            id: 'req1',
            courseId: 'c1',
            sectionId: 's1',
            teacherId: 't1',
            weeklyLectures: 1,
          ),
        ],
        config: simpleConfig(),
      );

      final report = ConstraintValidator.validateTimetable(
        input: input,
        entries: const [
          TimetableEntry(
            id: 'e1',
            generationId: 'g1',
            courseId: 'c1',
            teacherId: 't1',
            sectionId: 's1',
            classroomId: 'r1',
            day: 'Monday',
            startSlotIndex: 0,
          ),
        ],
      );

      expect(
        report.violations.any(
          (v) => v.type == HardConstraintType.teacherAvailability,
        ),
        isTrue,
      );
    });

    test('enforces laboratory room requirement for lab courses', () {
      final input = SchedulingInput(
        teachers: const [
          Teacher(
            id: 't1',
            name: 'T1',
            department: 'CS',
            email: '',
            maxDailyHours: 4,
            maxWeeklyHours: 10,
          ),
        ],
        courses: const [
          Course(
            id: 'c_lab',
            code: 'CS1L',
            name: 'Programming Lab',
            creditHours: 1,
            durationSlots: 2,
            isLab: true,
          ),
        ],
        sections: const [
          StudentSection(
            id: 's1',
            code: 'S1',
            name: 'Sec 1',
            program: 'BSCS',
            semester: 1,
            studentCount: 30,
          ),
        ],
        classrooms: const [
          Classroom(
            id: 'r1',
            code: 'R1',
            name: 'Lecture Room',
            capacity: 50,
            type: ClassroomType.lecture,
          ),
        ],
        requirements: const [
          CourseRequirement(
            id: 'req1',
            courseId: 'c_lab',
            sectionId: 's1',
            teacherId: 't1',
            weeklyLectures: 1,
            durationSlots: 2,
          ),
        ],
        config: simpleConfig(),
      );

      final report = ConstraintValidator.validateTimetable(
        input: input,
        entries: const [
          TimetableEntry(
            id: 'e1',
            generationId: 'g1',
            courseId: 'c_lab',
            teacherId: 't1',
            sectionId: 's1',
            classroomId: 'r1',
            day: 'Monday',
            startSlotIndex: 0,
            durationSlots: 2,
            isLab: true,
          ),
        ],
      );

      expect(
        report.violations.any(
          (v) => v.type == HardConstraintType.labRoomRequired,
        ),
        isTrue,
      );
    });
  });

  group('MRV, Backtracking & Rollback', () {
    test('uses MRV selection and solves constrained backtracking instance with rollback', () {
      // Teacher t1 is restricted so the lab course only fits in 1 slot,
      // forcing MRV selection and clean rollback when exploring.
      final config = const ScheduleConfig(
        workingDays: ['Monday'],
        timeSlots: [
          TimeSlotConfig(slotIndex: 0, startTime: '08:30', endTime: '09:30'),
          TimeSlotConfig(slotIndex: 1, startTime: '09:30', endTime: '10:30'),
          TimeSlotConfig(slotIndex: 2, startTime: '10:30', endTime: '11:30'),
        ],
      );

      final input = SchedulingInput(
        teachers: const [
          Teacher(
            id: 't1',
            name: 'Constrained Teacher',
            department: 'CS',
            email: '',
            maxDailyHours: 3,
            maxWeeklyHours: 3,
            availability: [
              // Block slot 0 so 2-slot lab MUST occupy slots [1, 2],
              // forcing the 1-slot lecture to slot 0!
              TeacherAvailability(
                id: 'ta_block',
                teacherId: 't1',
                day: 'Monday',
                slotIndex: 0,
                isAvailable: false,
              ),
            ],
          ),
          Teacher(
            id: 't2',
            name: 'Flexible Teacher',
            department: 'CS',
            email: '',
            maxDailyHours: 3,
            maxWeeklyHours: 3,
          ),
        ],
        courses: const [
          Course(
            id: 'c_theory',
            code: 'CS-101',
            name: 'Theory',
            creditHours: 1,
            durationSlots: 1,
          ),
          Course(
            id: 'c_lab',
            code: 'CS-101L',
            name: 'Lab',
            creditHours: 1,
            durationSlots: 2,
            isLab: true,
          ),
        ],
        sections: const [
          StudentSection(
            id: 's1',
            code: 'BSCS-1A',
            name: 'Sec 1A',
            program: 'BSCS',
            semester: 1,
            studentCount: 30,
          ),
        ],
        classrooms: const [
          Classroom(
            id: 'r1',
            code: 'R1',
            name: 'Room 1',
            capacity: 40,
            type: ClassroomType.lecture,
          ),
          Classroom(
            id: 'lab1',
            code: 'LAB1',
            name: 'Lab 1',
            capacity: 40,
            type: ClassroomType.lab,
          ),
        ],
        requirements: const [
          CourseRequirement(
            id: 'req1',
            courseId: 'c_theory',
            sectionId: 's1',
            teacherId: 't2',
            weeklyLectures: 1,
            durationSlots: 1,
          ),
          CourseRequirement(
            id: 'req2',
            courseId: 'c_lab',
            sectionId: 's1',
            teacherId: 't1',
            weeklyLectures: 1,
            durationSlots: 2,
          ),
        ],
        config: config,
      );

      final output = const BacktrackingScheduler().solve(
        input: input,
        generationId: 'g_mrv',
      );

      expect(output.isComplete, isTrue);
      expect(output.stats.mrvSelections, greaterThanOrEqualTo(2));
      final labEntry = output.entries.firstWhere((e) => e.isLab);
      final theoryEntry = output.entries.firstWhere((e) => !e.isLab);
      expect(labEntry.startSlotIndex, equals(1));
      expect(labEntry.classroomId, equals('lab1'));
      expect(theoryEntry.startSlotIndex, equals(0));
      final val = ConstraintValidator.validateTimetable(
        input: input,
        entries: output.entries,
      );
      expect(val.isComplete, isTrue);
    });

    test('triggers backtracking & rollback cleanly when earlier choice causes wipeout', () {
      // 3 slots, 1 teacher t1 teaches 2 lectures (1h each) and 1 lab (2h) isn't feasible;
      // use 2 sections and 2 rooms where only a non-first placement works for t1 + s1.
      final config = const ScheduleConfig(
        workingDays: ['Monday'],
        timeSlots: [
          TimeSlotConfig(slotIndex: 0, startTime: '08:30', endTime: '09:30'),
          TimeSlotConfig(slotIndex: 1, startTime: '09:30', endTime: '10:30'),
        ],
        enableForwardChecking: true,
      );

      final input = SchedulingInput(
        teachers: const [
          Teacher(
            id: 't1',
            name: 'T1',
            department: 'CS',
            email: '',
            maxDailyHours: 2,
            maxWeeklyHours: 2,
          ),
          Teacher(
            id: 't2',
            name: 'T2',
            department: 'CS',
            email: '',
            maxDailyHours: 2,
            maxWeeklyHours: 2,
          ),
        ],
        courses: const [
          Course(id: 'c1', code: 'C1', name: 'C1', creditHours: 1),
          Course(id: 'c2', code: 'C2', name: 'C2', creditHours: 1),
          Course(id: 'c3', code: 'C3', name: 'C3', creditHours: 1),
        ],
        sections: const [
          StudentSection(
            id: 's1',
            code: 'S1',
            name: 'S1',
            program: 'BSCS',
            semester: 1,
            studentCount: 25,
          ),
          StudentSection(
            id: 's2',
            code: 'S2',
            name: 'S2',
            program: 'BSCS',
            semester: 1,
            studentCount: 25,
          ),
        ],
        classrooms: const [
          Classroom(
            id: 'r1',
            code: 'R1',
            name: 'R1',
            capacity: 30,
            type: ClassroomType.lecture,
          ),
          Classroom(
            id: 'r2',
            code: 'R2',
            name: 'R2',
            capacity: 30,
            type: ClassroomType.lecture,
          ),
        ],
        requirements: const [
          CourseRequirement(
            id: 'req1',
            courseId: 'c1',
            sectionId: 's1',
            teacherId: 't1',
            weeklyLectures: 1,
          ),
          CourseRequirement(
            id: 'req2',
            courseId: 'c2',
            sectionId: 's2',
            teacherId: 't1',
            weeklyLectures: 1,
          ),
          CourseRequirement(
            id: 'req3',
            courseId: 'c3',
            sectionId: 's1',
            teacherId: 't2',
            weeklyLectures: 1,
          ),
        ],
        config: config,
      );

      final result = const BacktrackingScheduler().solve(
        input: input,
        generationId: 'g_bt',
      );
      expect(result.isComplete, isTrue);
      final report = ConstraintValidator.validateTimetable(
        input: input,
        entries: result.entries,
      );
      expect(report.isComplete, isTrue);
    });

    test('solves full sample university dataset with zero hard-constraint violations', () {
      final sample = SampleUniversityData.build();
      expect(sample.teachers.length, greaterThanOrEqualTo(8));
      expect(sample.courses.length, greaterThanOrEqualTo(8));
      expect(sample.sections.length, greaterThanOrEqualTo(3));
      expect(sample.classrooms.length, greaterThanOrEqualTo(5));

      final input = SchedulingInput(
        teachers: sample.teachers,
        courses: sample.courses,
        sections: sample.sections,
        classrooms: sample.classrooms,
        requirements: sample.requirements,
        config: sample.config,
      );

      final result = const SchedulingCoordinator().runPipeline(
        SchedulingPipelineRequest(input: input),
      );

      expect(result.isComplete, isTrue);
      expect(result.unscheduledTasks, isEmpty);
      expect(result.scheduledLectures, equals(input.totalRequiredLectures));
      expect(result.validationReport.isComplete, isTrue);
      expect(result.validationReport.conflictCount, equals(0));
      expect(result.finalBreakdown.fitnessScore, greaterThan(0));
      expect(result.optimizationReport, isNotNull);
      expect(result.adaptiveAIReport, isNotNull);
    });

    test('handles impossible scheduling configuration gracefully', () {
      final input = SchedulingInput(
        teachers: const [
          Teacher(
            id: 't1',
            name: 'Only Teacher',
            department: 'CS',
            email: '',
            maxDailyHours: 2,
            maxWeeklyHours: 2,
          ),
        ],
        courses: const [
          Course(
            id: 'c_lab',
            code: 'CS-LAB',
            name: 'Big Lab',
            creditHours: 1,
            durationSlots: 2,
            isLab: true,
          ),
        ],
        sections: const [
          StudentSection(
            id: 's1',
            code: 'HUGE-SEC',
            name: 'Large Cohort',
            program: 'BSCS',
            semester: 6,
            studentCount: 90,
          ),
        ],
        classrooms: const [
          // Only a lecture hall of cap 40 -> fails BOTH lab requirement & capacity!
          Classroom(
            id: 'r1',
            code: 'R-SMALL',
            name: 'Small Room',
            capacity: 40,
            type: ClassroomType.lecture,
          ),
        ],
        requirements: const [
          CourseRequirement(
            id: 'req1',
            courseId: 'c_lab',
            sectionId: 's1',
            teacherId: 't1',
            weeklyLectures: 1,
            durationSlots: 2,
          ),
        ],
        config: simpleConfig(),
      );

      final result = const SchedulingCoordinator().runPipeline(
        SchedulingPipelineRequest(input: input),
      );

      expect(result.isComplete, isFalse);
      expect(result.validationReport.isComplete, isFalse);
      expect(result.unscheduledTasks.length, equals(1));
      expect(
        result.algorithmStats.terminationReason,
        equals(TerminationReason.infeasibleInput),
      );
    });
  });

  group('Optimization & Adaptive AI Engine', () {
    test('calculates exact fitness formula 100 / (1 + TotalPenalty)', () {
      final config = const ScheduleConfig(
        workingDays: ['Monday', 'Tuesday'],
        timeSlots: [
          TimeSlotConfig(slotIndex: 0, startTime: '08:30', endTime: '09:30'),
          TimeSlotConfig(slotIndex: 1, startTime: '09:30', endTime: '10:30'),
          TimeSlotConfig(slotIndex: 2, startTime: '10:30', endTime: '11:30'),
        ],
        maxConsecutiveLectures: 2,
      );

      final input = SchedulingInput(
        teachers: const [
          Teacher(
            id: 't1',
            name: 'Dr. Test',
            department: 'CS',
            email: '',
            maxDailyHours: 3,
            maxWeeklyHours: 6,
          ),
        ],
        courses: const [
          Course(id: 'c1', code: 'C1', name: 'C1', creditHours: 2),
        ],
        sections: const [
          StudentSection(
            id: 's1',
            code: 'S1',
            name: 'S1',
            program: 'BSCS',
            semester: 1,
            studentCount: 30,
          ),
        ],
        classrooms: const [
          Classroom(
            id: 'r1',
            code: 'R1',
            name: 'R1',
            capacity: 40,
            type: ClassroomType.lecture,
          ),
          Classroom(
            id: 'r2',
            code: 'R2',
            name: 'R2',
            capacity: 40,
            type: ClassroomType.lecture,
          ),
        ],
        requirements: const [
          CourseRequirement(
            id: 'req1',
            courseId: 'c1',
            sectionId: 's1',
            teacherId: 't1',
            weeklyLectures: 2,
          ),
        ],
        config: config,
      );

      // Put t1 at slot 0 (r1) and slot 2 (r2) on Monday -> 1 gap (slot 1),
      // 1 teacher room change + 1 section room change = 2 room changes,
      // avg = 2 / 2 = 1.0/day -> Mon excess = |2-1|-0.5 = 0.5, Tue excess = |0-1|-0.5 = 0.5 => uneven = 1.0.
      const entries = [
        TimetableEntry(
          id: 'e1',
          generationId: 'g',
          courseId: 'c1',
          teacherId: 't1',
          sectionId: 's1',
          classroomId: 'r1',
          day: 'Monday',
          startSlotIndex: 0,
        ),
        TimetableEntry(
          id: 'e2',
          generationId: 'g',
          courseId: 'c1',
          teacherId: 't1',
          sectionId: 's1',
          classroomId: 'r2',
          day: 'Monday',
          startSlotIndex: 2,
        ),
      ];

      final breakdown = const OptimizationEngine().evaluate(
        input: input,
        entries: entries,
        weights: PenaltyWeights.defaults,
      );

      expect(breakdown.teacherGapCount, equals(1));
      expect(breakdown.excessiveConsecutiveCount, equals(0));
      expect(breakdown.teacherRoomChangeCount, equals(1));
      expect(breakdown.sectionRoomChangeCount, equals(1));
      expect(breakdown.unevenWorkloadScore, closeTo(1.0, 0.001));

      final expectedPenalty = 1 * 5.0 + 0 * 4.0 + 1.0 * 3.0 + 2 * 2.0; // 12.0
      final expectedFitness = 100.0 / (1.0 + expectedPenalty);
      expect(breakdown.totalPenalty, closeTo(expectedPenalty, 0.001));
      expect(breakdown.fitnessScore, closeTo(expectedFitness, 0.001));
    });

    test('adaptive AI adjusts dominant weights within safe bounds', () {
      const ai = AdaptiveAIEngine();
      const base = PenaltyWeights.defaults;
      const skewed = SoftPenaltyBreakdown(
        teacherGapCount: 8,
        excessiveConsecutiveCount: 0,
        unevenWorkloadScore: 0.0,
        teacherRoomChangeCount: 1,
        sectionRoomChangeCount: 0,
        weights: base,
        teacherGapPenalty: 40.0,
        excessiveConsecutivePenalty: 0.0,
        unevenWorkloadPenalty: 0.0,
        roomChangePenalty: 2.0,
        totalPenalty: 42.0,
        fitnessScore: 100.0 / 43.0,
      );

      final result = ai.adaptWeights(currentWeights: base, breakdown: skewed);

      expect(result.weights.teacherGap, greaterThan(base.teacherGap));
      expect(
        result.weights.teacherGap,
        lessThanOrEqualTo(PenaltyWeights.maxTeacherGap),
      );
      expect(
        result.weights.excessiveConsecutive,
        greaterThanOrEqualTo(PenaltyWeights.minExcessiveConsecutive),
      );
      expect(
        result.weights.unevenWorkload,
        greaterThanOrEqualTo(PenaltyWeights.minUnevenWorkload),
      );
      expect(
        result.weights.roomChange,
        greaterThanOrEqualTo(PenaltyWeights.minRoomChange),
      );
      expect(result.adjustments.length, equals(4));
    });
  });
}
