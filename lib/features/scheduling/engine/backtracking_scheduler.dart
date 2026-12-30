import 'dart:math';

import '../../models/classroom.dart';
import '../../models/schedule_config.dart';
import '../../models/scheduling_result.dart';
import '../../models/teacher.dart';
import '../../models/timetable_entry.dart';
import 'constraint_validator.dart';
import 'scheduling_models.dart';

class BacktrackingOutput {
  final List<TimetableEntry> entries;
  final List<UnscheduledTaskInfo> unscheduledTasks;
  final AlgorithmStats stats;
  final bool isComplete;

  const BacktrackingOutput({
    required this.entries,
    required this.unscheduledTasks,
    required this.stats,
    required this.isComplete,
  });
}

class _PrunedRecord {
  final int taskIndex;
  final AssignmentCandidate candidate;

  const _PrunedRecord(this.taskIndex, this.candidate);
}

/// Genuine Constraint Satisfaction scheduler implementing:
/// - Recursive Backtracking with explicit rollback trail
/// - Minimum Remaining Values (MRV) variable selection
/// - Deterministic tie-breaking: lab/duration -> degree -> course/section/lecture
/// - Forward Checking with domain wipeout pruning
/// - Configurable time and iteration budgets
/// - Best partial solution preservation when no complete solution is found
class BacktrackingScheduler {
  const BacktrackingScheduler();

  BacktrackingOutput solve({
    required SchedulingInput input,
    required String generationId,
    PenaltyWeights? guidanceWeights,
    int dayRotationOffset = 0,
    int? overrideMaxIterations,
    int? overrideTimeLimitMs,
    void Function(String message, double progress)? onProgress,
  }) {
    final stopwatch = Stopwatch()..start();
    final config = input.config;
    final maxIterations =
        overrideMaxIterations ?? config.maxBacktrackIterations;
    final timeLimitMs = overrideTimeLimitMs ?? config.timeLimitMs;
    final useForwardChecking = config.enableForwardChecking;

    final tasks = LectureTask.expandFromInput(input);
    final teachers = input.teacherMap;
    final classrooms = input.classroomMap;

    if (tasks.isEmpty) {
      stopwatch.stop();
      return BacktrackingOutput(
        entries: const [],
        unscheduledTasks: const [],
        isComplete: true,
        stats: AlgorithmStats(
          visitedNodes: 0,
          backtracks: 0,
          iterations: 0,
          elapsedMs: stopwatch.elapsedMilliseconds,
          terminationReason: TerminationReason.completeSolution,
          diagnosticMessage: 'No course lecture requirements configured.',
        ),
      );
    }

    // Check global structural feasibility quickly (e.g., no working days or slots).
    if (config.workingDays.isEmpty || config.teachableSlots.isEmpty) {
      stopwatch.stop();
      return BacktrackingOutput(
        entries: const [],
        unscheduledTasks: tasks
            .map(
              (t) => _toUnscheduled(
                t,
                'No working days or time slots configured.',
              ),
            )
            .toList(),
        isComplete: false,
        stats: AlgorithmStats(
          visitedNodes: 0,
          backtracks: 0,
          iterations: 0,
          elapsedMs: stopwatch.elapsedMilliseconds,
          terminationReason: TerminationReason.infeasibleInput,
          diagnosticMessage:
              'Configure at least one working day and one non-break time slot.',
        ),
      );
    }

    // Build initial unary-valid domains for every task.
    final n = tasks.length;
    final domains = List<List<AssignmentCandidate>>.generate(n, (i) {
      final task = tasks[i];
      final teacher = teachers[task.teacherId]!;
      return _buildInitialDomain(
        task: task,
        teacher: teacher,
        classrooms: input.classrooms,
        config: config,
        dayRotationOffset: dayRotationOffset,
      );
    });

    // Check for tasks with empty initial domains (infeasible unary constraints).
    final emptyDomainTasks = <LectureTask>[];
    for (var i = 0; i < n; i++) {
      if (domains[i].isEmpty) {
        emptyDomainTasks.add(tasks[i]);
      }
    }

    // Also pre-check weekly hour limits per teacher vs total required hours.
    final requiredTeacherHours = <String, int>{};
    for (final t in tasks) {
      requiredTeacherHours[t.teacherId] =
          (requiredTeacherHours[t.teacherId] ?? 0) + t.durationSlots;
    }
    String? capacityDiagnostic;
    for (final entry in requiredTeacherHours.entries) {
      final teacher = teachers[entry.key];
      if (teacher != null &&
          teacher.maxWeeklyHours > 0 &&
          entry.value > teacher.maxWeeklyHours) {
        capacityDiagnostic =
            '${teacher.name} is assigned ${entry.value}h/week, exceeding max weekly limit (${teacher.maxWeeklyHours}h).';
        break;
      }
    }

    // Precompute constraint neighbor lists (tasks sharing teacher or section).
    final neighbors = List<List<int>>.generate(n, (i) {
      final list = <int>[];
      for (var j = 0; j < n; j++) {
        if (i == j) continue;
        if (tasks[i].teacherId == tasks[j].teacherId ||
            tasks[i].sectionId == tasks[j].sectionId) {
          list.add(j);
        }
      }
      return list;
    });

    // Active assignment state.
    final assigned = List<AssignmentCandidate?>.filled(n, null);
    final teacherDailyHours = <String, Map<String, int>>{};
    final teacherWeeklyHours = <String, int>{};
    final activeTeacherSlots = <String, List<_OccupiedInterval>>{};
    final activeSectionSlots = <String, List<_OccupiedInterval>>{};
    final activeRoomSlots = <String, List<_OccupiedInterval>>{};

    // Track best solution seen (complete or partial).
    var bestAssignedCount = 0;
    final bestAssignment = List<AssignmentCandidate?>.filled(n, null);

    // Real algorithm telemetry.
    var visitedNodes = 0;
    var backtracks = 0;
    var iterations = 0;
    var forwardCheckPrunings = 0;
    var domainWipeouts = 0;
    var mrvSelections = 0;
    var peakDepth = 0;
    var hitIterationLimit = false;
    var hitTimeLimit = false;
    var foundComplete = false;

    void recordBest(int depth) {
      if (depth > bestAssignedCount) {
        bestAssignedCount = depth;
        for (var i = 0; i < n; i++) {
          bestAssignment[i] = assigned[i];
        }
      }
    }

    bool conflictsWithOccupied(
      List<_OccupiedInterval>? intervals,
      String day,
      int start,
      int duration,
    ) {
      if (intervals == null || intervals.isEmpty) return false;
      final end = start + duration;
      for (final iv in intervals) {
        if (iv.day == day && start < iv.end && iv.start < end) {
          return true;
        }
      }
      return false;
    }

    bool isLocallyConsistent(LectureTask task, AssignmentCandidate cand) {
      final teacher = teachers[task.teacherId]!;
      final weekly = teacherWeeklyHours[task.teacherId] ?? 0;
      if (teacher.maxWeeklyHours > 0 &&
          weekly + task.durationSlots > teacher.maxWeeklyHours) {
        return false;
      }
      final dayMap = teacherDailyHours[task.teacherId];
      final daily = dayMap?[cand.day] ?? 0;
      if (teacher.maxDailyHours > 0 &&
          daily + task.durationSlots > teacher.maxDailyHours) {
        return false;
      }
      if (conflictsWithOccupied(
        activeTeacherSlots[task.teacherId],
        cand.day,
        cand.startSlotIndex,
        task.durationSlots,
      )) {
        return false;
      }
      if (conflictsWithOccupied(
        activeSectionSlots[task.sectionId],
        cand.day,
        cand.startSlotIndex,
        task.durationSlots,
      )) {
        return false;
      }
      if (conflictsWithOccupied(
        activeRoomSlots[cand.classroomId],
        cand.day,
        cand.startSlotIndex,
        task.durationSlots,
      )) {
        return false;
      }
      return true;
    }

    void place(int idx, AssignmentCandidate cand) {
      final task = tasks[idx];
      assigned[idx] = cand;
      teacherWeeklyHours[task.teacherId] =
          (teacherWeeklyHours[task.teacherId] ?? 0) + task.durationSlots;
      final dayMap = teacherDailyHours.putIfAbsent(
        task.teacherId,
        () => <String, int>{},
      );
      dayMap[cand.day] = (dayMap[cand.day] ?? 0) + task.durationSlots;
      final interval = _OccupiedInterval(
        cand.day,
        cand.startSlotIndex,
        cand.startSlotIndex + task.durationSlots,
      );
      activeTeacherSlots.putIfAbsent(task.teacherId, () => []).add(interval);
      activeSectionSlots.putIfAbsent(task.sectionId, () => []).add(interval);
      activeRoomSlots.putIfAbsent(cand.classroomId, () => []).add(interval);
    }

    void unplace(int idx, AssignmentCandidate cand) {
      final task = tasks[idx];
      assigned[idx] = null;
      teacherWeeklyHours[task.teacherId] =
          (teacherWeeklyHours[task.teacherId] ?? task.durationSlots) -
          task.durationSlots;
      final dayMap = teacherDailyHours[task.teacherId]!;
      dayMap[cand.day] =
          (dayMap[cand.day] ?? task.durationSlots) - task.durationSlots;
      activeTeacherSlots[task.teacherId]!.removeLast();
      activeSectionSlots[task.sectionId]!.removeLast();
      activeRoomSlots[cand.classroomId]!.removeLast();
    }

    /// Selects unassigned variable using Minimum Remaining Values (MRV)
    /// with deterministic tie-breaking:
    ///   1. Smallest remaining valid domain size
    ///   2. Lab / longer duration first
    ///   3. Degree heuristic (most unassigned conflicting neighbors)
    ///   4. Lexicographic (task already sorted by courseCode, sectionCode, lectureNumber)
    int selectMrvTask() {
      mrvSelections++;
      var bestIdx = -1;
      var bestDomainSize = 1 << 30;
      var bestDuration = -1;
      var bestIsLab = -1;
      var bestDegree = -1;

      for (var i = 0; i < n; i++) {
        if (assigned[i] != null) continue;
        final domSize = domains[i].length;
        if (domSize < bestDomainSize) {
          bestIdx = i;
          bestDomainSize = domSize;
          bestDuration = tasks[i].durationSlots;
          bestIsLab = tasks[i].isLab ? 1 : 0;
          bestDegree = -1; // lazily computed on tie
        } else if (domSize == bestDomainSize) {
          final task = tasks[i];
          final isLab = task.isLab ? 1 : 0;
          if (isLab > bestIsLab ||
              (isLab == bestIsLab && task.durationSlots > bestDuration)) {
            bestIdx = i;
            bestDuration = task.durationSlots;
            bestIsLab = isLab;
            bestDegree = -1;
          } else if (isLab == bestIsLab && task.durationSlots == bestDuration) {
            if (bestDegree == -1) {
              bestDegree = neighbors[bestIdx]
                  .where((nb) => assigned[nb] == null)
                  .length;
            }
            final deg = neighbors[i].where((nb) => assigned[nb] == null).length;
            if (deg > bestDegree) {
              bestIdx = i;
              bestDegree = deg;
            }
          }
        }
      }
      return bestIdx;
    }

    List<AssignmentCandidate> orderCandidates(
      LectureTask task,
      List<AssignmentCandidate> domain,
    ) {
      if (guidanceWeights == null || domain.length <= 1) {
        return List<AssignmentCandidate>.from(domain);
      }

      // Light soft-constraint ordering bias while strictly keeping determinism.
      final scored = domain.map((cand) {
        final score = _estimatePlacementCost(
          task: task,
          cand: cand,
          teacherSlots: activeTeacherSlots[task.teacherId],
          sectionSlots: activeSectionSlots[task.sectionId],
          activeRoomSlotsByDay: assigned,
          tasks: tasks,
          classroom: classrooms[cand.classroomId]!,
          config: config,
          weights: guidanceWeights,
          teacherDailyMap: teacherDailyHours[task.teacherId],
          teacherWeekly: teacherWeeklyHours[task.teacherId] ?? 0,
        );
        return _ScoredCandidate(cand, score);
      }).toList();

      scored.sort((a, b) {
        final cmp = a.score.compareTo(b.score);
        if (cmp != 0) return cmp;
        final dCmp = a.candidate.dayOrder.compareTo(b.candidate.dayOrder);
        if (dCmp != 0) return dCmp;
        final sCmp = a.candidate.startSlotIndex.compareTo(
          b.candidate.startSlotIndex,
        );
        if (sCmp != 0) return sCmp;
        return a.candidate.classroomId.compareTo(b.candidate.classroomId);
      });

      return scored.map((e) => e.candidate).toList();
    }

    bool backtrack(int depth) {
      if (depth > peakDepth) peakDepth = depth;
      recordBest(depth);

      if (depth == n) {
        foundComplete = true;
        return true;
      }

      if (iterations >= maxIterations) {
        hitIterationLimit = true;
        return false;
      }
      if (stopwatch.elapsedMilliseconds >= timeLimitMs) {
        hitTimeLimit = true;
        return false;
      }

      final taskIdx = selectMrvTask();
      if (taskIdx == -1) return false;
      final task = tasks[taskIdx];
      final currentDomain = domains[taskIdx];

      if (currentDomain.isEmpty) {
        domainWipeouts++;
        return false;
      }

      final candidates = orderCandidates(task, currentDomain);
      for (final cand in candidates) {
        iterations++;
        visitedNodes++;

        if (iterations % 1000 == 0) {
          onProgress?.call(
            'Exploring search tree ($visitedNodes nodes, $backtracks backtracks)...',
            min(0.65, 0.1 + (depth / max(1, n)) * 0.55),
          );
        }

        if (iterations >= maxIterations) {
          hitIterationLimit = true;
          return false;
        }
        if (stopwatch.elapsedMilliseconds >= timeLimitMs) {
          hitTimeLimit = true;
          return false;
        }

        if (!isLocallyConsistent(task, cand)) {
          continue;
        }

        place(taskIdx, cand);

        final pruned = <_PrunedRecord>[];
        var wipeout = false;

        if (useForwardChecking) {
          final teacher = teachers[task.teacherId]!;
          final newDaily = teacherDailyHours[task.teacherId]![cand.day]!;
          final newWeekly = teacherWeeklyHours[task.teacherId]!;

          for (var j = 0; j < n; j++) {
            if (assigned[j] != null) continue;
            final other = tasks[j];
            final otherDomain = domains[j];
            final sharesTeacher = other.teacherId == task.teacherId;
            final sharesSection = other.sectionId == task.sectionId;

            for (var k = otherDomain.length - 1; k >= 0; k--) {
              final oc = otherDomain[k];
              var shouldPrune = false;

              if (sharesTeacher) {
                if (teacher.maxWeeklyHours > 0 &&
                    newWeekly + other.durationSlots > teacher.maxWeeklyHours) {
                  shouldPrune = true;
                } else if (oc.day == cand.day &&
                    teacher.maxDailyHours > 0 &&
                    newDaily + other.durationSlots > teacher.maxDailyHours) {
                  shouldPrune = true;
                }
              }

              if (!shouldPrune &&
                  (sharesTeacher ||
                      sharesSection ||
                      oc.classroomId == cand.classroomId)) {
                if (cand.overlapsWithSlotRange(
                  oc.day,
                  oc.startSlotIndex,
                  other.durationSlots,
                  task.durationSlots,
                )) {
                  shouldPrune = true;
                }
              }

              if (shouldPrune) {
                pruned.add(_PrunedRecord(j, oc));
                otherDomain.removeAt(k);
                forwardCheckPrunings++;
              }
            }

            if (otherDomain.isEmpty) {
              wipeout = true;
              domainWipeouts++;
              break;
            }
          }
        }

        if (!wipeout) {
          if (backtrack(depth + 1)) {
            return true;
          }
        }

        // Rollback forward-checked domain pruning in reverse order.
        for (var p = pruned.length - 1; p >= 0; p--) {
          final rec = pruned[p];
          domains[rec.taskIndex].add(rec.candidate);
        }

        unplace(taskIdx, cand);
        backtracks++;

        if (hitIterationLimit || hitTimeLimit) {
          return false;
        }
      }

      return false;
    }

    // Only run full backtracking when no structural impossibility is already proven.
    if (emptyDomainTasks.isEmpty && capacityDiagnostic == null) {
      onProgress?.call('Starting MRV backtracking search...', 0.1);
      backtrack(0);
    }

    // If no complete solution exists (e.g., infeasible config), build the best
    // strictly valid partial schedule using greedy MRV without empty-domain abort.
    if (!foundComplete) {
      final greedyBest = _buildBestValidPartialGreedy(
        tasks: tasks,
        teachers: teachers,
        classrooms: input.classrooms,
        config: config,
        dayRotationOffset: dayRotationOffset,
      );
      if (greedyBest.assignedCount > bestAssignedCount) {
        bestAssignedCount = greedyBest.assignedCount;
        for (var i = 0; i < n; i++) {
          bestAssignment[i] = greedyBest.assignments[i];
        }
      }
    }

    stopwatch.stop();

    final entries = <TimetableEntry>[];
    final unscheduled = <UnscheduledTaskInfo>[];

    for (var i = 0; i < n; i++) {
      final task = tasks[i];
      final cand = bestAssignment[i];
      if (cand != null) {
        entries.add(
          TimetableEntry(
            id: '${generationId}_${task.taskId}',
            generationId: generationId,
            courseId: task.courseId,
            teacherId: task.teacherId,
            sectionId: task.sectionId,
            classroomId: cand.classroomId,
            day: cand.day,
            startSlotIndex: cand.startSlotIndex,
            durationSlots: task.durationSlots,
            lectureNumber: task.lectureNumber,
            isLab: task.isLab,
          ),
        );
      } else {
        final reason = _diagnoseUnscheduled(
          task: task,
          teacher: teachers[task.teacherId]!,
          classrooms: input.classrooms,
          config: config,
          emptyDomain: domains[i].isEmpty,
          capacityDiagnostic: capacityDiagnostic,
          hitLimit: hitIterationLimit || hitTimeLimit,
        );
        unscheduled.add(_toUnscheduled(task, reason));
      }
    }

    final TerminationReason terminationReason;
    String? diagnostic;
    if (foundComplete) {
      terminationReason = TerminationReason.completeSolution;
      diagnostic = 'All $n required lectures scheduled validly.';
    } else if (emptyDomainTasks.isNotEmpty) {
      terminationReason = TerminationReason.infeasibleInput;
      diagnostic =
          '${emptyDomainTasks.length} lecture(s) have zero feasible room/time slots '
          '(e.g., ${emptyDomainTasks.first.courseCode} for ${emptyDomainTasks.first.sectionCode}).';
    } else if (capacityDiagnostic != null) {
      terminationReason = TerminationReason.infeasibleInput;
      diagnostic = capacityDiagnostic;
    } else if (hitTimeLimit) {
      terminationReason = TerminationReason.timeLimit;
      diagnostic =
          'Time budget (${timeLimitMs}ms) reached after $iterations iterations; preserved best partial schedule (${entries.length}/$n).';
    } else if (hitIterationLimit) {
      terminationReason = TerminationReason.iterationLimit;
      diagnostic =
          'Iteration limit ($maxIterations) reached; preserved best partial schedule (${entries.length}/$n).';
    } else {
      terminationReason = TerminationReason.searchExhausted;
      diagnostic =
          'Search space exhausted without finding a complete valid timetable; preserved best valid partial schedule (${entries.length}/$n).';
    }

    return BacktrackingOutput(
      entries: entries,
      unscheduledTasks: unscheduled,
      isComplete: foundComplete && unscheduled.isEmpty,
      stats: AlgorithmStats(
        visitedNodes: visitedNodes,
        backtracks: backtracks,
        iterations: iterations,
        elapsedMs: stopwatch.elapsedMilliseconds,
        forwardCheckPrunings: forwardCheckPrunings,
        domainWipeouts: domainWipeouts,
        mrvSelections: mrvSelections,
        peakDepth: peakDepth,
        terminationReason: terminationReason,
        diagnosticMessage: diagnostic,
      ),
    );
  }

  List<AssignmentCandidate> _buildInitialDomain({
    required LectureTask task,
    required Teacher teacher,
    required List<Classroom> classrooms,
    required ScheduleConfig config,
    required int dayRotationOffset,
  }) {
    final candidates = <AssignmentCandidate>[];
    final sortedRooms = List<Classroom>.from(classrooms)
      ..sort((a, b) {
        // Non-lab courses prefer lecture rooms first to preserve lab capacity.
        if (!task.isLab) {
          final labCmp = (a.isLab ? 1 : 0).compareTo(b.isLab ? 1 : 0);
          if (labCmp != 0) return labCmp;
        }
        // Best-fit room capacity first.
        final capCmp = a.capacity.compareTo(b.capacity);
        if (capCmp != 0) return capCmp;
        return a.code.compareTo(b.code);
      });

    final dayCount = config.workingDays.length;
    final orderedDays = <String>[
      for (var i = 0; i < dayCount; i++)
        config.workingDays[(i + dayRotationOffset) % dayCount],
    ];

    final slotIndices = config.teachableSlots.map((s) => s.slotIndex).toList()
      ..sort();

    for (var dayOrder = 0; dayOrder < orderedDays.length; dayOrder++) {
      final day = orderedDays[dayOrder];
      for (final startSlot in slotIndices) {
        for (final room in sortedRooms) {
          final cand = AssignmentCandidate(
            day: day,
            startSlotIndex: startSlot,
            classroomId: room.id,
            dayOrder: dayOrder,
          );
          final err = ConstraintValidator.checkUnaryConstraints(
            task: task,
            candidate: cand,
            teacher: teacher,
            classroom: room,
            config: config,
          );
          if (err == null) {
            candidates.add(cand);
          }
        }
      }
    }

    return candidates;
  }

  double _estimatePlacementCost({
    required LectureTask task,
    required AssignmentCandidate cand,
    required List<_OccupiedInterval>? teacherSlots,
    required List<_OccupiedInterval>? sectionSlots,
    required List<AssignmentCandidate?> activeRoomSlotsByDay,
    required List<LectureTask> tasks,
    required Classroom classroom,
    required ScheduleConfig config,
    required PenaltyWeights weights,
    required Map<String, int>? teacherDailyMap,
    required int teacherWeekly,
  }) {
    var cost = 0.0;

    // Slight preference to spread sections/teachers across days rather than packing Mon.
    final currentDayHours = teacherDailyMap?[cand.day] ?? 0;
    final avgTarget =
        (teacherWeekly + task.durationSlots) /
        max(1, config.workingDays.length);
    if (currentDayHours + task.durationSlots > avgTarget + 0.5) {
      cost += weights.unevenWorkload * 0.8;
    }

    // Prefer keeping teacher compact (no unnecessary gaps) without exceeding consecutive cap.
    if (teacherSlots != null) {
      final sameDaySlots = <int>[];
      for (final iv in teacherSlots) {
        if (iv.day == cand.day) {
          for (var s = iv.start; s < iv.end; s++) {
            sameDaySlots.add(s);
          }
        }
      }
      if (sameDaySlots.isNotEmpty) {
        final newStart = cand.startSlotIndex;
        final newEnd = cand.startSlotIndex + task.durationSlots - 1;
        sameDaySlots.sort();
        final minExisting = sameDaySlots.first;
        final maxExisting = sameDaySlots.last;

        // Count non-break gaps introduced between existing and new slot.
        if (newStart > maxExisting + 1) {
          var gap = 0;
          for (var s = maxExisting + 1; s < newStart; s++) {
            if (config.slotByIndex(s) != null && !config.isBreakSlot(s)) {
              gap++;
            }
          }
          cost += gap * weights.teacherGap;
        } else if (newEnd + 1 < minExisting) {
          var gap = 0;
          for (var s = newEnd + 1; s < minExisting; s++) {
            if (config.slotByIndex(s) != null && !config.isBreakSlot(s)) {
              gap++;
            }
          }
          cost += gap * weights.teacherGap;
        }

        // Check if consecutive run exceeds limit.
        final combined = {...sameDaySlots};
        for (var s = newStart; s <= newEnd; s++) {
          combined.add(s);
        }
        final sorted = combined.toList()..sort();
        var streak = 1;
        for (var i = 1; i < sorted.length; i++) {
          if (sorted[i] == sorted[i - 1] + 1) {
            streak++;
            if (streak > config.maxConsecutiveLectures) {
              cost += weights.excessiveConsecutive;
            }
          } else {
            streak = 1;
          }
        }
      }
    }

    // Prefer keeping same room for same-day section/teacher lectures.
    for (var i = 0; i < tasks.length; i++) {
      final placed = activeRoomSlotsByDay[i];
      if (placed == null || placed.day != cand.day) continue;
      final other = tasks[i];
      if ((other.sectionId == task.sectionId ||
              other.teacherId == task.teacherId) &&
          placed.classroomId != cand.classroomId) {
        cost += weights.roomChange * 0.5;
      }
    }

    // Avoid wasting lab rooms on theory lectures.
    if (!task.isLab && classroom.isLab) {
      cost += 1.5;
    }

    return cost;
  }

  _GreedyPartialResult _buildBestValidPartialGreedy({
    required List<LectureTask> tasks,
    required Map<String, Teacher> teachers,
    required List<Classroom> classrooms,
    required ScheduleConfig config,
    required int dayRotationOffset,
  }) {
    final n = tasks.length;
    final assignments = List<AssignmentCandidate?>.filled(n, null);
    final placedEntries = <TimetableEntry>[];
    final roomMap = {for (final r in classrooms) r.id: r};

    final domains = List<List<AssignmentCandidate>>.generate(
      n,
      (i) => _buildInitialDomain(
        task: tasks[i],
        teacher: teachers[tasks[i].teacherId]!,
        classrooms: classrooms,
        config: config,
        dayRotationOffset: dayRotationOffset,
      ),
    );

    final unplaced = List<int>.generate(n, (i) => i);
    while (unplaced.isNotEmpty) {
      // Pick the unplaced task with smallest currently valid domain size.
      var bestPos = 0;
      var bestValidCount = 1 << 30;
      AssignmentCandidate? bestCandidate;

      for (var p = 0; p < unplaced.length; p++) {
        final idx = unplaced[p];
        final task = tasks[idx];
        final teacher = teachers[task.teacherId]!;
        var validCount = 0;
        AssignmentCandidate? firstValid;

        for (final cand in domains[idx]) {
          final room = roomMap[cand.classroomId]!;
          if (ConstraintValidator.canAssign(
            task: task,
            candidate: cand,
            assignedEntries: placedEntries,
            teacher: teacher,
            classroom: room,
            config: config,
          )) {
            validCount++;
            firstValid ??= cand;
          }
        }

        if (validCount > 0 && validCount < bestValidCount) {
          bestValidCount = validCount;
          bestPos = p;
          bestCandidate = firstValid;
        }
      }

      if (bestCandidate == null) break;
      final taskIdx = unplaced.removeAt(bestPos);
      final task = tasks[taskIdx];
      assignments[taskIdx] = bestCandidate;
      placedEntries.add(
        TimetableEntry(
          id: 'partial_${task.taskId}',
          generationId: 'partial',
          courseId: task.courseId,
          teacherId: task.teacherId,
          sectionId: task.sectionId,
          classroomId: bestCandidate.classroomId,
          day: bestCandidate.day,
          startSlotIndex: bestCandidate.startSlotIndex,
          durationSlots: task.durationSlots,
          lectureNumber: task.lectureNumber,
          isLab: task.isLab,
        ),
      );
    }

    return _GreedyPartialResult(assignments, placedEntries.length);
  }

  UnscheduledTaskInfo _toUnscheduled(LectureTask task, String reason) {
    return UnscheduledTaskInfo(
      courseId: task.courseId,
      courseCode: task.courseCode,
      courseName: task.courseName,
      sectionId: task.sectionId,
      sectionCode: task.sectionCode,
      teacherId: task.teacherId,
      teacherName: task.teacherName,
      lectureNumber: task.lectureNumber,
      durationSlots: task.durationSlots,
      isLab: task.isLab,
      reason: reason,
    );
  }

  String _diagnoseUnscheduled({
    required LectureTask task,
    required Teacher teacher,
    required List<Classroom> classrooms,
    required ScheduleConfig config,
    required bool emptyDomain,
    required String? capacityDiagnostic,
    required bool hitLimit,
  }) {
    if (emptyDomain) {
      final eligibleRooms = classrooms
          .where(
            (r) => r.capacity >= task.studentCount && (!task.isLab || r.isLab),
          )
          .toList();
      if (eligibleRooms.isEmpty) {
        if (task.isLab) {
          return 'No laboratory room has capacity >= ${task.studentCount} for ${task.sectionCode}.';
        }
        return 'No classroom has capacity >= ${task.studentCount} for ${task.sectionCode}.';
      }
      if (config.teachableSlots.length < task.durationSlots) {
        return 'No contiguous ${task.durationSlots}-slot window available without breaks.';
      }
      return 'No feasible room/time slot respects ${teacher.name}\'s availability and room schedule.';
    }
    if (capacityDiagnostic != null) return capacityDiagnostic;
    if (hitLimit) {
      return 'Search stopped at configured iteration/time limit before placing this lecture.';
    }
    return 'All compatible room/time slots conflict with other required lectures.';
  }
}

class _OccupiedInterval {
  final String day;
  final int start;
  final int end;

  const _OccupiedInterval(this.day, this.start, this.end);
}

class _ScoredCandidate {
  final AssignmentCandidate candidate;
  final double score;

  const _ScoredCandidate(this.candidate, this.score);
}

class _GreedyPartialResult {
  final List<AssignmentCandidate?> assignments;
  final int assignedCount;

  const _GreedyPartialResult(this.assignments, this.assignedCount);
}
