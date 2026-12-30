import 'schedule_config.dart';
import 'timetable_entry.dart';

enum HardConstraintType {
  teacherOverlap,
  classroomOverlap,
  sectionOverlap,
  classroomCapacity,
  teacherAvailability,
  classroomAvailability,
  labRoomRequired,
  breakSlotViolation,
  slotOutOfBounds,
  teacherDailyLimit,
  teacherWeeklyLimit,
  unscheduledLecture;

  String get label {
    switch (this) {
      case HardConstraintType.teacherOverlap:
        return 'Teacher Overlap';
      case HardConstraintType.classroomOverlap:
        return 'Classroom Overlap';
      case HardConstraintType.sectionOverlap:
        return 'Section Overlap';
      case HardConstraintType.classroomCapacity:
        return 'Room Capacity';
      case HardConstraintType.teacherAvailability:
        return 'Teacher Availability';
      case HardConstraintType.classroomAvailability:
        return 'Room Availability';
      case HardConstraintType.labRoomRequired:
        return 'Lab Room Required';
      case HardConstraintType.breakSlotViolation:
        return 'Break Slot Conflict';
      case HardConstraintType.slotOutOfBounds:
        return 'Invalid Time Slot';
      case HardConstraintType.teacherDailyLimit:
        return 'Teacher Daily Limit';
      case HardConstraintType.teacherWeeklyLimit:
        return 'Teacher Weekly Limit';
      case HardConstraintType.unscheduledLecture:
        return 'Unscheduled Lecture';
    }
  }
}

class HardViolation {
  final HardConstraintType type;
  final String message;
  final String? entryId;
  final String? relatedEntryId;

  const HardViolation({
    required this.type,
    required this.message,
    this.entryId,
    this.relatedEntryId,
  });

  Map<String, Object?> toJson() => {
    'type': type.name,
    'message': message,
    'entryId': entryId,
    'relatedEntryId': relatedEntryId,
  };
}

class ValidationReport {
  final List<HardViolation> violations;
  final int requiredLectures;
  final int scheduledLectures;

  const ValidationReport({
    required this.violations,
    required this.requiredLectures,
    required this.scheduledLectures,
  });

  bool get isValid => violations.isEmpty;

  bool get isComplete =>
      violations.isEmpty && scheduledLectures == requiredLectures;

  int get conflictCount => violations.length;

  int get assignmentConflictCount => violations
      .where((v) => v.type != HardConstraintType.unscheduledLecture)
      .length;

  int get unscheduledCount =>
      (requiredLectures - scheduledLectures).clamp(0, requiredLectures);

  Map<HardConstraintType, int> get countsByType {
    final map = <HardConstraintType, int>{};
    for (final v in violations) {
      map[v.type] = (map[v.type] ?? 0) + 1;
    }
    return map;
  }
}

enum TerminationReason {
  completeSolution,
  searchExhausted,
  iterationLimit,
  timeLimit,
  infeasibleInput;

  String get label {
    switch (this) {
      case TerminationReason.completeSolution:
        return 'Complete Valid Solution Found';
      case TerminationReason.searchExhausted:
        return 'Search Space Exhausted (No Complete Solution)';
      case TerminationReason.iterationLimit:
        return 'Iteration Limit Reached';
      case TerminationReason.timeLimit:
        return 'Time Limit Reached';
      case TerminationReason.infeasibleInput:
        return 'Infeasible Scheduling Configuration';
    }
  }
}

class UnscheduledTaskInfo {
  final String courseId;
  final String courseCode;
  final String courseName;
  final String sectionId;
  final String sectionCode;
  final String teacherId;
  final String teacherName;
  final int lectureNumber;
  final int durationSlots;
  final bool isLab;
  final String reason;

  const UnscheduledTaskInfo({
    required this.courseId,
    required this.courseCode,
    required this.courseName,
    required this.sectionId,
    required this.sectionCode,
    required this.teacherId,
    required this.teacherName,
    required this.lectureNumber,
    required this.durationSlots,
    required this.isLab,
    required this.reason,
  });
}

class AlgorithmStats {
  final int visitedNodes;
  final int backtracks;
  final int iterations;
  final int elapsedMs;
  final int forwardCheckPrunings;
  final int domainWipeouts;
  final int mrvSelections;
  final int peakDepth;
  final TerminationReason terminationReason;
  final String? diagnosticMessage;

  const AlgorithmStats({
    required this.visitedNodes,
    required this.backtracks,
    required this.iterations,
    required this.elapsedMs,
    this.forwardCheckPrunings = 0,
    this.domainWipeouts = 0,
    this.mrvSelections = 0,
    this.peakDepth = 0,
    required this.terminationReason,
    this.diagnosticMessage,
  });

  Map<String, Object?> toJson() => {
    'visitedNodes': visitedNodes,
    'backtracks': backtracks,
    'iterations': iterations,
    'elapsedMs': elapsedMs,
    'forwardCheckPrunings': forwardCheckPrunings,
    'domainWipeouts': domainWipeouts,
    'mrvSelections': mrvSelections,
    'peakDepth': peakDepth,
    'terminationReason': terminationReason.name,
    'diagnosticMessage': diagnosticMessage,
  };
}

class SoftPenaltyBreakdown {
  final int teacherGapCount;
  final int excessiveConsecutiveCount;
  final double unevenWorkloadScore;
  final int teacherRoomChangeCount;
  final int sectionRoomChangeCount;
  final PenaltyWeights weights;
  final double teacherGapPenalty;
  final double excessiveConsecutivePenalty;
  final double unevenWorkloadPenalty;
  final double roomChangePenalty;
  final double totalPenalty;
  final double fitnessScore;

  const SoftPenaltyBreakdown({
    required this.teacherGapCount,
    required this.excessiveConsecutiveCount,
    required this.unevenWorkloadScore,
    required this.teacherRoomChangeCount,
    required this.sectionRoomChangeCount,
    required this.weights,
    required this.teacherGapPenalty,
    required this.excessiveConsecutivePenalty,
    required this.unevenWorkloadPenalty,
    required this.roomChangePenalty,
    required this.totalPenalty,
    required this.fitnessScore,
  });

  int get totalRoomChangeCount =>
      teacherRoomChangeCount + sectionRoomChangeCount;

  Map<String, double> get penaltyShares {
    if (totalPenalty <= 0.0001) {
      return {
        'teacherGap': 0,
        'excessiveConsecutive': 0,
        'unevenWorkload': 0,
        'roomChange': 0,
      };
    }
    return {
      'teacherGap': teacherGapPenalty / totalPenalty,
      'excessiveConsecutive': excessiveConsecutivePenalty / totalPenalty,
      'unevenWorkload': unevenWorkloadPenalty / totalPenalty,
      'roomChange': roomChangePenalty / totalPenalty,
    };
  }
}

class FitnessStep {
  final int step;
  final double fitness;
  final double totalPenalty;
  final String phase;
  final String description;

  const FitnessStep({
    required this.step,
    required this.fitness,
    required this.totalPenalty,
    required this.phase,
    required this.description,
  });
}

class OptimizationReport {
  final SoftPenaltyBreakdown initialBreakdown;
  final SoftPenaltyBreakdown finalBreakdown;
  final int iterationsRun;
  final int acceptedMoves;
  final int elapsedMs;
  final List<FitnessStep> fitnessHistory;

  const OptimizationReport({
    required this.initialBreakdown,
    required this.finalBreakdown,
    required this.iterationsRun,
    required this.acceptedMoves,
    required this.elapsedMs,
    required this.fitnessHistory,
  });

  double get fitnessDelta =>
      finalBreakdown.fitnessScore - initialBreakdown.fitnessScore;

  double get penaltyReduction =>
      initialBreakdown.totalPenalty - finalBreakdown.totalPenalty;
}

class WeightAdjustment {
  final String metric;
  final double previousWeight;
  final double updatedWeight;
  final double violationShare;
  final String reason;

  const WeightAdjustment({
    required this.metric,
    required this.previousWeight,
    required this.updatedWeight,
    required this.violationShare,
    required this.reason,
  });

  double get delta => updatedWeight - previousWeight;
}

class AdaptiveRecommendation {
  final String category;
  final String title;
  final String detail;
  final String severity; // 'high', 'medium', 'low', 'info'

  const AdaptiveRecommendation({
    required this.category,
    required this.title,
    required this.detail,
    this.severity = 'info',
  });
}

class AdaptiveAIReport {
  final PenaltyWeights baselineWeights;
  final PenaltyWeights adaptedWeights;
  final List<WeightAdjustment> adjustments;
  final SoftPenaltyBreakdown beforeStandardized;
  final SoftPenaltyBreakdown afterStandardized;
  final SoftPenaltyBreakdown afterWeighted;
  final int candidateRunsEvaluated;
  final bool adoptedImprovedCandidate;
  final String summary;
  final List<AdaptiveRecommendation> recommendations;

  const AdaptiveAIReport({
    required this.baselineWeights,
    required this.adaptedWeights,
    required this.adjustments,
    required this.beforeStandardized,
    required this.afterStandardized,
    required this.afterWeighted,
    required this.candidateRunsEvaluated,
    required this.adoptedImprovedCandidate,
    required this.summary,
    required this.recommendations,
  });

  double get standardizedFitnessGain =>
      afterStandardized.fitnessScore - beforeStandardized.fitnessScore;

  double get standardizedPenaltyReduction =>
      beforeStandardized.totalPenalty - afterStandardized.totalPenalty;
}

class TeacherWorkloadSummary {
  final String teacherId;
  final String teacherName;
  final int assignedSlots;
  final int maxWeeklyHours;
  final int maxDailyHours;
  final Map<String, int> slotsPerDay;
  final int gapCount;
  final int excessiveConsecutiveCount;
  final int roomChanges;

  const TeacherWorkloadSummary({
    required this.teacherId,
    required this.teacherName,
    required this.assignedSlots,
    required this.maxWeeklyHours,
    required this.maxDailyHours,
    required this.slotsPerDay,
    required this.gapCount,
    required this.excessiveConsecutiveCount,
    required this.roomChanges,
  });
}

class SchedulingResult {
  final String generationId;
  final DateTime generatedAt;
  final String strategyLabel;
  final List<TimetableEntry> entries;
  final List<UnscheduledTaskInfo> unscheduledTasks;
  final int requiredLectures;
  final AlgorithmStats algorithmStats;
  final ValidationReport validationReport;
  final SoftPenaltyBreakdown? initialBreakdown;
  final SoftPenaltyBreakdown finalBreakdown;
  final OptimizationReport? optimizationReport;
  final AdaptiveAIReport? adaptiveAIReport;
  final List<TeacherWorkloadSummary> teacherWorkloads;

  const SchedulingResult({
    required this.generationId,
    required this.generatedAt,
    required this.strategyLabel,
    required this.entries,
    required this.unscheduledTasks,
    required this.requiredLectures,
    required this.algorithmStats,
    required this.validationReport,
    this.initialBreakdown,
    required this.finalBreakdown,
    this.optimizationReport,
    this.adaptiveAIReport,
    this.teacherWorkloads = const [],
  });

  bool get isComplete =>
      validationReport.isComplete &&
      entries.length == requiredLectures &&
      unscheduledTasks.isEmpty;

  int get scheduledLectures => entries.length;
}
