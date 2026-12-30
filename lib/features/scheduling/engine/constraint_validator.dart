import '../../../core/utils/time_utils.dart';
import '../../models/classroom.dart';
import '../../models/schedule_config.dart';
import '../../models/scheduling_result.dart';
import '../../models/teacher.dart';
import '../../models/timetable_entry.dart';
import 'scheduling_models.dart';

/// Stateless hard-constraint validator used both incrementally during search
/// and independently after generation/optimization to guarantee correctness.
class ConstraintValidator {
  const ConstraintValidator._();

  /// Checks whether [task] placed at [candidate] satisfies ALL unary hard constraints.
  static String? checkUnaryConstraints({
    required LectureTask task,
    required AssignmentCandidate candidate,
    required Teacher teacher,
    required Classroom classroom,
    required ScheduleConfig config,
  }) {
    if (!config.workingDays.contains(candidate.day)) {
      return 'Day "${candidate.day}" is not a configured working day.';
    }

    for (var offset = 0; offset < task.durationSlots; offset++) {
      final slotIdx = candidate.startSlotIndex + offset;
      final slotConfig = config.slotByIndex(slotIdx);
      if (slotConfig == null) {
        return 'Slot index $slotIdx is out of bounds for the daily schedule.';
      }
      if (slotConfig.isBreak) {
        return 'Lecture overlaps break slot "${slotConfig.displayLabel}".';
      }
      if (!teacher.isAvailableAt(candidate.day, slotIdx)) {
        return '${teacher.name} is unavailable on ${candidate.day} (${slotConfig.label}).';
      }
      if (!classroom.isAvailableAt(candidate.day, slotIdx)) {
        return '${classroom.code} is unavailable on ${candidate.day} (${slotConfig.label}).';
      }
    }

    if (classroom.capacity < task.studentCount) {
      return '${classroom.code} capacity (${classroom.capacity}) < section size (${task.studentCount}).';
    }

    if (task.isLab && !classroom.isLab) {
      return 'Lab course ${task.courseCode} requires a laboratory room, not ${classroom.code}.';
    }

    if (teacher.maxDailyHours > 0 &&
        task.durationSlots > teacher.maxDailyHours) {
      return 'Lecture duration (${task.durationSlots}h) exceeds ${teacher.name} max daily hours (${teacher.maxDailyHours}h).';
    }

    if (teacher.maxWeeklyHours > 0 &&
        task.durationSlots > teacher.maxWeeklyHours) {
      return 'Lecture duration (${task.durationSlots}h) exceeds ${teacher.name} max weekly hours (${teacher.maxWeeklyHours}h).';
    }

    return null;
  }

  /// Checks whether placing [task] at [candidate] conflicts with any existing
  /// [assignedEntries] or teacher hour caps.
  static bool canAssign({
    required LectureTask task,
    required AssignmentCandidate candidate,
    required List<TimetableEntry> assignedEntries,
    required Teacher teacher,
    required Classroom classroom,
    required ScheduleConfig config,
  }) {
    if (checkUnaryConstraints(
          task: task,
          candidate: candidate,
          teacher: teacher,
          classroom: classroom,
          config: config,
        ) !=
        null) {
      return false;
    }

    var teacherDailySlots = 0;
    var teacherWeeklySlots = 0;

    for (final existing in assignedEntries) {
      final overlaps = candidate.overlapsWithSlotRange(
        existing.day,
        existing.startSlotIndex,
        existing.durationSlots,
        task.durationSlots,
      );

      if (overlaps) {
        if (existing.teacherId == task.teacherId) return false;
        if (existing.classroomId == candidate.classroomId) return false;
        if (existing.sectionId == task.sectionId) return false;
      }

      if (existing.teacherId == task.teacherId) {
        teacherWeeklySlots += existing.durationSlots;
        if (existing.day == candidate.day) {
          teacherDailySlots += existing.durationSlots;
        }
      }
    }

    if (teacher.maxDailyHours > 0 &&
        teacherDailySlots + task.durationSlots > teacher.maxDailyHours) {
      return false;
    }

    if (teacher.maxWeeklyHours > 0 &&
        teacherWeeklySlots + task.durationSlots > teacher.maxWeeklyHours) {
      return false;
    }

    return true;
  }

  /// Runs a completely independent full-schedule validation over [entries]
  /// against [input]. Every hard constraint is checked from scratch.
  static ValidationReport validateTimetable({
    required SchedulingInput input,
    required List<TimetableEntry> entries,
  }) {
    final violations = <HardViolation>[];
    final teachers = input.teacherMap;
    final courses = input.courseMap;
    final sections = input.sectionMap;
    final classrooms = input.classroomMap;
    final config = input.config;

    final teacherDailyHours = <String, Map<String, int>>{};
    final teacherWeeklyHours = <String, int>{};

    // 1. Per-entry unary hard constraints.
    for (final entry in entries) {
      final teacher = teachers[entry.teacherId];
      final course = courses[entry.courseId];
      final section = sections[entry.sectionId];
      final room = classrooms[entry.classroomId];

      if (teacher == null ||
          course == null ||
          section == null ||
          room == null) {
        violations.add(
          HardViolation(
            type: HardConstraintType.slotOutOfBounds,
            message:
                'Entry references missing teacher, course, section, or room.',
            entryId: entry.id,
          ),
        );
        continue;
      }

      if (!config.workingDays.contains(entry.day)) {
        violations.add(
          HardViolation(
            type: HardConstraintType.slotOutOfBounds,
            message:
                '${course.code} (${section.code}) is placed on non-working day ${entry.day}.',
            entryId: entry.id,
          ),
        );
      }

      for (var offset = 0; offset < entry.durationSlots; offset++) {
        final slotIdx = entry.startSlotIndex + offset;
        final slot = config.slotByIndex(slotIdx);
        if (slot == null) {
          violations.add(
            HardViolation(
              type: HardConstraintType.slotOutOfBounds,
              message:
                  '${course.code} (${section.code}) occupies out-of-bounds slot $slotIdx on ${entry.day}.',
              entryId: entry.id,
            ),
          );
          continue;
        }
        if (slot.isBreak) {
          violations.add(
            HardViolation(
              type: HardConstraintType.breakSlotViolation,
              message:
                  '${course.code} (${section.code}) overlaps break "${slot.displayLabel}" on ${entry.day}.',
              entryId: entry.id,
            ),
          );
        }
        if (!teacher.isAvailableAt(entry.day, slotIdx)) {
          violations.add(
            HardViolation(
              type: HardConstraintType.teacherAvailability,
              message:
                  '${teacher.name} is unavailable on ${entry.day} ${slot.label} for ${course.code}.',
              entryId: entry.id,
            ),
          );
        }
        if (!room.isAvailableAt(entry.day, slotIdx)) {
          violations.add(
            HardViolation(
              type: HardConstraintType.classroomAvailability,
              message:
                  '${room.code} is unavailable on ${entry.day} ${slot.label} for ${course.code}.',
              entryId: entry.id,
            ),
          );
        }
      }

      if (room.capacity < section.studentCount) {
        violations.add(
          HardViolation(
            type: HardConstraintType.classroomCapacity,
            message:
                '${room.code} (cap ${room.capacity}) is too small for ${section.code} (${section.studentCount} students).',
            entryId: entry.id,
          ),
        );
      }

      final requiresLab = entry.isLab || course.isLab;
      if (requiresLab && !room.isLab) {
        violations.add(
          HardViolation(
            type: HardConstraintType.labRoomRequired,
            message:
                'Lab course ${course.code} (${section.code}) must be assigned to a laboratory room (found ${room.code}).',
            entryId: entry.id,
          ),
        );
      }

      teacherWeeklyHours[entry.teacherId] =
          (teacherWeeklyHours[entry.teacherId] ?? 0) + entry.durationSlots;
      final dailyMap = teacherDailyHours.putIfAbsent(
        entry.teacherId,
        () => <String, int>{},
      );
      dailyMap[entry.day] = (dailyMap[entry.day] ?? 0) + entry.durationSlots;
    }

    // 2. Pairwise overlap checks: teacher, classroom, section.
    for (var i = 0; i < entries.length; i++) {
      final a = entries[i];
      for (var j = i + 1; j < entries.length; j++) {
        final b = entries[j];
        if (a.day != b.day) continue;
        final overlaps = TimeUtils.rangesOverlap(
          startA: a.startSlotIndex,
          durationA: a.durationSlots,
          startB: b.startSlotIndex,
          durationB: b.durationSlots,
        );
        if (!overlaps) continue;

        final courseA = courses[a.courseId]?.code ?? a.courseId;
        final courseB = courses[b.courseId]?.code ?? b.courseId;

        if (a.teacherId == b.teacherId) {
          final name = teachers[a.teacherId]?.name ?? a.teacherId;
          violations.add(
            HardViolation(
              type: HardConstraintType.teacherOverlap,
              message:
                  'Teacher overlap: $name assigned to $courseA and $courseB on ${a.day} (slot ${a.startSlotIndex}).',
              entryId: a.id,
              relatedEntryId: b.id,
            ),
          );
        }

        if (a.classroomId == b.classroomId) {
          final code = classrooms[a.classroomId]?.code ?? a.classroomId;
          violations.add(
            HardViolation(
              type: HardConstraintType.classroomOverlap,
              message:
                  'Room overlap: $code double-booked for $courseA and $courseB on ${a.day} (slot ${a.startSlotIndex}).',
              entryId: a.id,
              relatedEntryId: b.id,
            ),
          );
        }

        if (a.sectionId == b.sectionId) {
          final code = sections[a.sectionId]?.code ?? a.sectionId;
          violations.add(
            HardViolation(
              type: HardConstraintType.sectionOverlap,
              message:
                  'Section overlap: $code has $courseA and $courseB simultaneously on ${a.day} (slot ${a.startSlotIndex}).',
              entryId: a.id,
              relatedEntryId: b.id,
            ),
          );
        }
      }
    }

    // 3. Teacher daily & weekly hour caps.
    for (final teacher in input.teachers) {
      final weekly = teacherWeeklyHours[teacher.id] ?? 0;
      if (teacher.maxWeeklyHours > 0 && weekly > teacher.maxWeeklyHours) {
        violations.add(
          HardViolation(
            type: HardConstraintType.teacherWeeklyLimit,
            message:
                '${teacher.name} assigned ${weekly}h/week, exceeding limit of ${teacher.maxWeeklyHours}h.',
          ),
        );
      }

      final dailyMap = teacherDailyHours[teacher.id] ?? const {};
      for (final dayEntry in dailyMap.entries) {
        if (teacher.maxDailyHours > 0 &&
            dayEntry.value > teacher.maxDailyHours) {
          violations.add(
            HardViolation(
              type: HardConstraintType.teacherDailyLimit,
              message:
                  '${teacher.name} assigned ${dayEntry.value}h on ${dayEntry.key}, exceeding daily limit of ${teacher.maxDailyHours}h.',
            ),
          );
        }
      }
    }

    // 4. Completeness check: match exact required lectures per requirement tuple.
    final requiredCounts = <String, int>{};
    for (final req in input.requirements) {
      if (req.weeklyLectures <= 0) continue;
      final key = '${req.courseId}|${req.sectionId}|${req.teacherId}';
      requiredCounts[key] = (requiredCounts[key] ?? 0) + req.weeklyLectures;
    }

    final scheduledCounts = <String, int>{};
    for (final entry in entries) {
      final key = '${entry.courseId}|${entry.sectionId}|${entry.teacherId}';
      scheduledCounts[key] = (scheduledCounts[key] ?? 0) + 1;
    }

    final requiredTotal = input.totalRequiredLectures;
    for (final entry in requiredCounts.entries) {
      final got = scheduledCounts[entry.key] ?? 0;
      if (got < entry.value) {
        final parts = entry.key.split('|');
        final cCode = courses[parts[0]]?.code ?? parts[0];
        final sCode = sections[parts[1]]?.code ?? parts[1];
        final missing = entry.value - got;
        violations.add(
          HardViolation(
            type: HardConstraintType.unscheduledLecture,
            message: '$missing unscheduled lecture(s) for $cCode ($sCode).',
          ),
        );
      }
    }

    return ValidationReport(
      violations: violations,
      requiredLectures: requiredTotal,
      scheduledLectures: entries.length,
    );
  }
}
