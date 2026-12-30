import 'dart:math';

import '../../models/schedule_config.dart';
import '../../models/scheduling_result.dart';
import '../../models/timetable_entry.dart';
import 'constraint_validator.dart';
import 'scheduling_models.dart';

class OptimizationOutput {
  final List<TimetableEntry> entries;
  final OptimizationReport report;

  const OptimizationOutput({required this.entries, required this.report});
}

/// Separate weighted soft-constraint optimization engine.
/// Uses bounded local search strictly preserving ALL hard constraints.
///
/// Fitness formula:
///   Fitness = 100 / (1 + TotalPenalty)
class OptimizationEngine {
  const OptimizationEngine();

  /// Computes exact soft-constraint penalties and fitness score.
  SoftPenaltyBreakdown evaluate({
    required SchedulingInput input,
    required List<TimetableEntry> entries,
    required PenaltyWeights weights,
  }) {
    final config = input.config;
    final maxConsecutive = config.maxConsecutiveLectures;

    // Group entries by teacher and by section per day.
    final teacherDayEntries = <String, Map<String, List<TimetableEntry>>>{};
    final sectionDayEntries = <String, Map<String, List<TimetableEntry>>>{};

    for (final entry in entries) {
      teacherDayEntries
          .putIfAbsent(entry.teacherId, () => {})
          .putIfAbsent(entry.day, () => [])
          .add(entry);
      sectionDayEntries
          .putIfAbsent(entry.sectionId, () => {})
          .putIfAbsent(entry.day, () => [])
          .add(entry);
    }

    var teacherGapCount = 0;
    var excessiveConsecutiveCount = 0;
    var unevenWorkloadScore = 0.0;
    var teacherRoomChangeCount = 0;
    var sectionRoomChangeCount = 0;

    final workingDayCount = max(1, config.workingDays.length);

    for (final teacherEntry in teacherDayEntries.entries) {
      final dayMap = teacherEntry.value;
      var totalSlots = 0;

      for (final day in config.workingDays) {
        final list = List<TimetableEntry>.from(dayMap[day] ?? const [])
          ..sort((a, b) => a.startSlotIndex.compareTo(b.startSlotIndex));
        if (list.isEmpty) continue;

        final occupiedSlots = <int>[];
        for (final e in list) {
          totalSlots += e.durationSlots;
          for (var offset = 0; offset < e.durationSlots; offset++) {
            occupiedSlots.add(e.startSlotIndex + offset);
          }
        }
        occupiedSlots.sort();

        // 1. Gaps: non-break idle slots strictly between first and last lecture.
        for (var i = 1; i < occupiedSlots.length; i++) {
          final prev = occupiedSlots[i - 1];
          final curr = occupiedSlots[i];
          if (curr > prev + 1) {
            for (var s = prev + 1; s < curr; s++) {
              final slotCfg = config.slotByIndex(s);
              if (slotCfg != null && !slotCfg.isBreak) {
                teacherGapCount++;
              }
            }
          }
        }

        // 2. Excessive consecutive slots (break resets streak).
        var streak = 1;
        for (var i = 1; i < occupiedSlots.length; i++) {
          if (occupiedSlots[i] == occupiedSlots[i - 1] + 1) {
            streak++;
            if (streak > maxConsecutive) {
              excessiveConsecutiveCount++;
            }
          } else {
            streak = 1;
          }
        }

        // 4a. Unnecessary teacher room changes between consecutive same-day lectures.
        for (var i = 1; i < list.length; i++) {
          if (list[i].classroomId != list[i - 1].classroomId) {
            teacherRoomChangeCount++;
          }
        }
      }

      // 3. Uneven daily teaching workload (deviation above 0.5h tolerance from mean).
      if (totalSlots > 0) {
        final avg = totalSlots / workingDayCount;
        for (final day in config.workingDays) {
          final daySlots = (dayMap[day] ?? const []).fold<int>(
            0,
            (sum, e) => sum + e.durationSlots,
          );
          final excess = (daySlots - avg).abs() - 0.5;
          if (excess > 0) {
            unevenWorkloadScore += excess;
          }
        }
      }
    }

    // 4b. Section room changes between same-day lectures (excluding forced lab transitions).
    for (final sectionEntry in sectionDayEntries.entries) {
      final dayMap = sectionEntry.value;
      for (final day in config.workingDays) {
        final list = List<TimetableEntry>.from(dayMap[day] ?? const [])
          ..sort((a, b) => a.startSlotIndex.compareTo(b.startSlotIndex));
        for (var i = 1; i < list.length; i++) {
          final prev = list[i - 1];
          final curr = list[i];
          if (prev.classroomId != curr.classroomId &&
              prev.isLab == curr.isLab) {
            sectionRoomChangeCount++;
          }
        }
      }
    }

    final roundedUneven = (unevenWorkloadScore * 100).round() / 100.0;
    final totalRoomChanges = teacherRoomChangeCount + sectionRoomChangeCount;

    final gapPenalty = teacherGapCount * weights.teacherGap;
    final consecutivePenalty =
        excessiveConsecutiveCount * weights.excessiveConsecutive;
    final workloadPenalty = roundedUneven * weights.unevenWorkload;
    final roomChangePenalty = totalRoomChanges * weights.roomChange;
    final totalPenalty =
        gapPenalty + consecutivePenalty + workloadPenalty + roomChangePenalty;
    final fitness = 100.0 / (1.0 + totalPenalty);

    return SoftPenaltyBreakdown(
      teacherGapCount: teacherGapCount,
      excessiveConsecutiveCount: excessiveConsecutiveCount,
      unevenWorkloadScore: roundedUneven,
      teacherRoomChangeCount: teacherRoomChangeCount,
      sectionRoomChangeCount: sectionRoomChangeCount,
      weights: weights,
      teacherGapPenalty: gapPenalty,
      excessiveConsecutivePenalty: consecutivePenalty,
      unevenWorkloadPenalty: workloadPenalty,
      roomChangePenalty: roomChangePenalty,
      totalPenalty: totalPenalty,
      fitnessScore: fitness,
    );
  }

  /// Computes per-teacher workload summaries for analytics display.
  List<TeacherWorkloadSummary> buildTeacherWorkloads({
    required SchedulingInput input,
    required List<TimetableEntry> entries,
  }) {
    final config = input.config;
    final summaries = <TeacherWorkloadSummary>[];

    for (final teacher in input.teachers) {
      final mine = entries.where((e) => e.teacherId == teacher.id).toList();
      final slotsPerDay = <String, int>{
        for (final d in config.workingDays) d: 0,
      };
      var totalSlots = 0;
      var gaps = 0;
      var excessive = 0;
      var roomChanges = 0;

      for (final day in config.workingDays) {
        final dayList = mine.where((e) => e.day == day).toList()
          ..sort((a, b) => a.startSlotIndex.compareTo(b.startSlotIndex));
        if (dayList.isEmpty) continue;

        final occupied = <int>[];
        var dayHours = 0;
        for (final e in dayList) {
          dayHours += e.durationSlots;
          totalSlots += e.durationSlots;
          for (var offset = 0; offset < e.durationSlots; offset++) {
            occupied.add(e.startSlotIndex + offset);
          }
        }
        slotsPerDay[day] = dayHours;
        occupied.sort();

        for (var i = 1; i < occupied.length; i++) {
          if (occupied[i] > occupied[i - 1] + 1) {
            for (var s = occupied[i - 1] + 1; s < occupied[i]; s++) {
              final cfg = config.slotByIndex(s);
              if (cfg != null && !cfg.isBreak) gaps++;
            }
          }
        }

        var streak = 1;
        for (var i = 1; i < occupied.length; i++) {
          if (occupied[i] == occupied[i - 1] + 1) {
            streak++;
            if (streak > config.maxConsecutiveLectures) excessive++;
          } else {
            streak = 1;
          }
        }

        for (var i = 1; i < dayList.length; i++) {
          if (dayList[i].classroomId != dayList[i - 1].classroomId) {
            roomChanges++;
          }
        }
      }

      summaries.add(
        TeacherWorkloadSummary(
          teacherId: teacher.id,
          teacherName: teacher.name,
          assignedSlots: totalSlots,
          maxWeeklyHours: teacher.maxWeeklyHours,
          maxDailyHours: teacher.maxDailyHours,
          slotsPerDay: slotsPerDay,
          gapCount: gaps,
          excessiveConsecutiveCount: excessive,
          roomChanges: roomChanges,
        ),
      );
    }

    return summaries;
  }

  /// Bounded local search improving soft constraints strictly without
  /// introducing ANY hard-constraint violations.
  OptimizationOutput optimize({
    required SchedulingInput input,
    required List<TimetableEntry> initialEntries,
    required PenaltyWeights weights,
    int? maxIterations,
    int? timeLimitMs,
    String phaseLabel = 'Local Search',
    void Function(String message, double progress)? onProgress,
  }) {
    final stopwatch = Stopwatch()..start();
    final config = input.config;
    final budgetIterations = maxIterations ?? config.maxOptimizationIterations;
    final budgetMs = timeLimitMs ?? max(1200, config.timeLimitMs ~/ 2);

    var bestEntries = List<TimetableEntry>.from(initialEntries);
    var bestBreakdown = evaluate(
      input: input,
      entries: bestEntries,
      weights: weights,
    );
    final initialBreakdown = bestBreakdown;

    final history = <FitnessStep>[
      FitnessStep(
        step: 0,
        fitness: bestBreakdown.fitnessScore,
        totalPenalty: bestBreakdown.totalPenalty,
        phase: phaseLabel,
        description: 'Initial valid schedule',
      ),
    ];

    if (bestEntries.length < 2) {
      stopwatch.stop();
      return OptimizationOutput(
        entries: bestEntries,
        report: OptimizationReport(
          initialBreakdown: initialBreakdown,
          finalBreakdown: bestBreakdown,
          iterationsRun: 0,
          acceptedMoves: 0,
          elapsedMs: stopwatch.elapsedMilliseconds,
          fitnessHistory: history,
        ),
      );
    }

    final teachers = input.teacherMap;
    final sections = input.sectionMap;
    final rooms = input.classrooms;
    final roomMap = input.classroomMap;
    final teachableSlotIndices =
        config.teachableSlots.map((s) => s.slotIndex).toList()..sort();

    // Deterministic PRNG for reproducible neighborhood exploration.
    final rng = Random(20260601);
    var iterationsRun = 0;
    var acceptedMoves = 0;

    for (var iter = 1; iter <= budgetIterations; iter++) {
      if (stopwatch.elapsedMilliseconds >= budgetMs) break;
      iterationsRun = iter;

      if (iter % 75 == 0) {
        onProgress?.call(
          '$phaseLabel optimization ($iter/$budgetIterations, fitness ${bestBreakdown.fitnessScore.toStringAsFixed(2)})...',
          0.65 + (iter / max(1, budgetIterations)) * 0.2,
        );
      }

      List<TimetableEntry>? candidateEntries;
      String? moveDescription;

      final moveRoll = rng.nextInt(10);
      if (moveRoll < 5) {
        // Move 1: Single-entry reschedule to a valid (day, slot, room).
        final idx = rng.nextInt(bestEntries.length);
        final target = bestEntries[idx];
        final day = config.workingDays[rng.nextInt(config.workingDays.length)];
        final slot =
            teachableSlotIndices[rng.nextInt(teachableSlotIndices.length)];
        final room = rooms[rng.nextInt(rooms.length)];

        if (day == target.day &&
            slot == target.startSlotIndex &&
            room.id == target.classroomId) {
          continue;
        }

        final teacher = teachers[target.teacherId];
        final section = sections[target.sectionId];
        if (teacher == null || section == null) continue;

        final others = <TimetableEntry>[
          for (var i = 0; i < bestEntries.length; i++)
            if (i != idx) bestEntries[i],
        ];

        final task = LectureTask(
          taskId: target.id,
          requirementId: '',
          courseId: target.courseId,
          courseCode: target.courseId,
          courseName: '',
          teacherId: target.teacherId,
          teacherName: teacher.name,
          sectionId: target.sectionId,
          sectionCode: section.code,
          studentCount: section.studentCount,
          lectureNumber: target.lectureNumber,
          durationSlots: target.durationSlots,
          isLab: target.isLab,
        );

        final cand = AssignmentCandidate(
          day: day,
          startSlotIndex: slot,
          classroomId: room.id,
          dayOrder: 0,
        );

        if (ConstraintValidator.canAssign(
          task: task,
          candidate: cand,
          assignedEntries: others,
          teacher: teacher,
          classroom: room,
          config: config,
        )) {
          candidateEntries = List<TimetableEntry>.from(bestEntries);
          candidateEntries[idx] = target.copyWith(
            day: day,
            startSlotIndex: slot,
            classroomId: room.id,
          );
          moveDescription =
              'Rescheduled lecture to $day slot $slot (${room.code})';
        }
      } else if (moveRoll < 8) {
        // Move 2: Room reassignment only (quick win for room change penalties).
        final idx = rng.nextInt(bestEntries.length);
        final target = bestEntries[idx];
        final room = rooms[rng.nextInt(rooms.length)];
        if (room.id == target.classroomId) continue;

        final teacher = teachers[target.teacherId];
        final section = sections[target.sectionId];
        if (teacher == null || section == null) continue;

        final others = <TimetableEntry>[
          for (var i = 0; i < bestEntries.length; i++)
            if (i != idx) bestEntries[i],
        ];

        final task = LectureTask(
          taskId: target.id,
          requirementId: '',
          courseId: target.courseId,
          courseCode: target.courseId,
          courseName: '',
          teacherId: target.teacherId,
          teacherName: teacher.name,
          sectionId: target.sectionId,
          sectionCode: section.code,
          studentCount: section.studentCount,
          lectureNumber: target.lectureNumber,
          durationSlots: target.durationSlots,
          isLab: target.isLab,
        );

        if (ConstraintValidator.canAssign(
          task: task,
          candidate: AssignmentCandidate(
            day: target.day,
            startSlotIndex: target.startSlotIndex,
            classroomId: room.id,
            dayOrder: 0,
          ),
          assignedEntries: others,
          teacher: teacher,
          classroom: room,
          config: config,
        )) {
          candidateEntries = List<TimetableEntry>.from(bestEntries);
          candidateEntries[idx] = target.copyWith(classroomId: room.id);
          moveDescription = 'Moved lecture to room ${room.code}';
        }
      } else {
        // Move 3: Pairwise swap of two same-duration entries.
        final idxA = rng.nextInt(bestEntries.length);
        final idxB = rng.nextInt(bestEntries.length);
        if (idxA == idxB) continue;

        final a = bestEntries[idxA];
        final b = bestEntries[idxB];
        if (a.durationSlots != b.durationSlots) continue;
        if (a.day == b.day && a.startSlotIndex == b.startSlotIndex) continue;

        final teacherA = teachers[a.teacherId];
        final teacherB = teachers[b.teacherId];
        final sectionA = sections[a.sectionId];
        final sectionB = sections[b.sectionId];
        final roomA = roomMap[a.classroomId];
        final roomB = roomMap[b.classroomId];
        if (teacherA == null ||
            teacherB == null ||
            sectionA == null ||
            sectionB == null ||
            roomA == null ||
            roomB == null) {
          continue;
        }

        final others = <TimetableEntry>[
          for (var i = 0; i < bestEntries.length; i++)
            if (i != idxA && i != idxB) bestEntries[i],
        ];

        final taskA = LectureTask(
          taskId: a.id,
          requirementId: '',
          courseId: a.courseId,
          courseCode: a.courseId,
          courseName: '',
          teacherId: a.teacherId,
          teacherName: teacherA.name,
          sectionId: a.sectionId,
          sectionCode: sectionA.code,
          studentCount: sectionA.studentCount,
          lectureNumber: a.lectureNumber,
          durationSlots: a.durationSlots,
          isLab: a.isLab,
        );
        final taskB = LectureTask(
          taskId: b.id,
          requirementId: '',
          courseId: b.courseId,
          courseCode: b.courseId,
          courseName: '',
          teacherId: b.teacherId,
          teacherName: teacherB.name,
          sectionId: b.sectionId,
          sectionCode: sectionB.code,
          studentCount: sectionB.studentCount,
          lectureNumber: b.lectureNumber,
          durationSlots: b.durationSlots,
          isLab: b.isLab,
        );

        final newA = a.copyWith(
          day: b.day,
          startSlotIndex: b.startSlotIndex,
          classroomId: b.classroomId,
        );
        final newB = b.copyWith(
          day: a.day,
          startSlotIndex: a.startSlotIndex,
          classroomId: a.classroomId,
        );

        // Verify both swapped lectures against remaining AND against each other.
        final okA = ConstraintValidator.canAssign(
          task: taskA,
          candidate: AssignmentCandidate(
            day: newA.day,
            startSlotIndex: newA.startSlotIndex,
            classroomId: newA.classroomId,
            dayOrder: 0,
          ),
          assignedEntries: others,
          teacher: teacherA,
          classroom: roomB,
          config: config,
        );
        if (!okA) continue;

        final withA = [...others, newA];
        final okB = ConstraintValidator.canAssign(
          task: taskB,
          candidate: AssignmentCandidate(
            day: newB.day,
            startSlotIndex: newB.startSlotIndex,
            classroomId: newB.classroomId,
            dayOrder: 0,
          ),
          assignedEntries: withA,
          teacher: teacherB,
          classroom: roomA,
          config: config,
        );
        if (!okB) continue;

        candidateEntries = List<TimetableEntry>.from(bestEntries);
        candidateEntries[idxA] = newA;
        candidateEntries[idxB] = newB;
        moveDescription = 'Swapped two lecture slots (${a.day} ↔ ${b.day})';
      }

      if (candidateEntries == null) continue;

      final candidateBreakdown = evaluate(
        input: input,
        entries: candidateEntries,
        weights: weights,
      );

      // Strictly accept improvements that lower total penalty.
      if (candidateBreakdown.totalPenalty < bestBreakdown.totalPenalty - 1e-6) {
        bestEntries = candidateEntries;
        bestBreakdown = candidateBreakdown;
        acceptedMoves++;
        history.add(
          FitnessStep(
            step: iter,
            fitness: bestBreakdown.fitnessScore,
            totalPenalty: bestBreakdown.totalPenalty,
            phase: phaseLabel,
            description: moveDescription ?? 'Accepted improving move',
          ),
        );
      }
    }

    stopwatch.stop();

    return OptimizationOutput(
      entries: bestEntries,
      report: OptimizationReport(
        initialBreakdown: initialBreakdown,
        finalBreakdown: bestBreakdown,
        iterationsRun: iterationsRun,
        acceptedMoves: acceptedMoves,
        elapsedMs: stopwatch.elapsedMilliseconds,
        fitnessHistory: history,
      ),
    );
  }
}
