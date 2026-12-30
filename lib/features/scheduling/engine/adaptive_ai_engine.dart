import 'dart:math';

import '../../models/schedule_config.dart';
import '../../models/scheduling_result.dart';
import '../../models/timetable_entry.dart';
import 'backtracking_scheduler.dart';
import 'constraint_validator.dart';
import 'optimization_engine.dart';
import 'scheduling_models.dart';

class AdaptiveAIOutput {
  final List<TimetableEntry> bestEntries;
  final AdaptiveAIReport report;
  final List<FitnessStep> extraHistory;

  const AdaptiveAIOutput({
    required this.bestEntries,
    required this.report,
    required this.extraHistory,
  });
}

/// Offline Adaptive Heuristic AI Engine (explicitly NOT a pretrained ML model).
///
/// How it operates:
/// 1. Evaluates the current valid schedule's soft-constraint violation profile.
/// 2. Computes each penalty category's percentage share of the total penalty.
/// 3. Adjusts soft-constraint weights within safe [min, max] bounds using
///    proportional reinforcement for dominant bottlenecks and gentle decay
///    for low-impact constraints.
/// 4. Generates candidate schedules using:
///    - Re-optimization with the adapted weights
///    - A soft-guided backtracking pass with adapted value ordering
/// 5. Compares EVERY candidate against the current best using standardized
///    baseline weights so improvements are genuine, never inflated by weight changes.
/// 6. Retains strictly better valid schedules and emits transparent explanations.
class AdaptiveAIEngine {
  const AdaptiveAIEngine();

  /// Computes bounded adapted weights from a penalty breakdown.
  ({PenaltyWeights weights, List<WeightAdjustment> adjustments}) adaptWeights({
    required PenaltyWeights currentWeights,
    required SoftPenaltyBreakdown breakdown,
  }) {
    final shares = breakdown.penaltyShares;
    final hasPenalty = breakdown.totalPenalty > 0.001;

    WeightAdjustment adjustOne({
      required String name,
      required double current,
      required double baseDefault,
      required double minBound,
      required double maxBound,
      required double share,
      required String unitSummary,
    }) {
      if (!hasPenalty) {
        return WeightAdjustment(
          metric: name,
          previousWeight: current,
          updatedWeight: current,
          violationShare: 0,
          reason: 'Zero violations observed; weight held steady.',
        );
      }

      double proposed;
      String reason;
      if (share >= 0.35) {
        proposed = current + 1.5 * share + 0.5;
        reason =
            '$unitSummary accounted for ${(share * 100).toStringAsFixed(1)}% of total penalty; boosted weight to prioritize compaction.';
      } else if (share >= 0.20) {
        proposed = current + 0.6;
        reason =
            '$unitSummary contributed ${(share * 100).toStringAsFixed(1)}% of total penalty; moderately increased weight.';
      } else if (share <= 0.05) {
        // Gentle pull back toward default to prevent runaway weights.
        proposed = current + (baseDefault - current) * 0.35;
        if ((proposed - current).abs() < 0.05) {
          proposed = max(minBound, current - 0.2);
        }
        reason =
            '$unitSummary contributed only ${(share * 100).toStringAsFixed(1)}% of total penalty; relaxed weight slightly within safe bounds.';
      } else {
        proposed = current;
        reason =
            '$unitSummary accounted for ${(share * 100).toStringAsFixed(1)}% of total penalty; kept weight balanced.';
      }

      final clamped =
          ((proposed.clamp(minBound, maxBound) * 10).round()) / 10.0;
      return WeightAdjustment(
        metric: name,
        previousWeight: current,
        updatedWeight: clamped,
        violationShare: share,
        reason: reason,
      );
    }

    final gapAdj = adjustOne(
      name: 'Teacher Scheduling Gap',
      current: currentWeights.teacherGap,
      baseDefault: PenaltyWeights.defaults.teacherGap,
      minBound: PenaltyWeights.minTeacherGap,
      maxBound: PenaltyWeights.maxTeacherGap,
      share: shares['teacherGap'] ?? 0,
      unitSummary: '${breakdown.teacherGapCount} teacher gap(s)',
    );

    final consecAdj = adjustOne(
      name: 'Excessive Consecutive Classes',
      current: currentWeights.excessiveConsecutive,
      baseDefault: PenaltyWeights.defaults.excessiveConsecutive,
      minBound: PenaltyWeights.minExcessiveConsecutive,
      maxBound: PenaltyWeights.maxExcessiveConsecutive,
      share: shares['excessiveConsecutive'] ?? 0,
      unitSummary:
          '${breakdown.excessiveConsecutiveCount} excessive consecutive slot(s)',
    );

    final workloadAdj = adjustOne(
      name: 'Uneven Daily Workload',
      current: currentWeights.unevenWorkload,
      baseDefault: PenaltyWeights.defaults.unevenWorkload,
      minBound: PenaltyWeights.minUnevenWorkload,
      maxBound: PenaltyWeights.maxUnevenWorkload,
      share: shares['unevenWorkload'] ?? 0,
      unitSummary:
          '${breakdown.unevenWorkloadScore.toStringAsFixed(2)} workload imbalance pts',
    );

    final roomAdj = adjustOne(
      name: 'Unnecessary Room Changes',
      current: currentWeights.roomChange,
      baseDefault: PenaltyWeights.defaults.roomChange,
      minBound: PenaltyWeights.minRoomChange,
      maxBound: PenaltyWeights.maxRoomChange,
      share: shares['roomChange'] ?? 0,
      unitSummary: '${breakdown.totalRoomChangeCount} room change(s)',
    );

    final adapted = PenaltyWeights(
      teacherGap: gapAdj.updatedWeight,
      excessiveConsecutive: consecAdj.updatedWeight,
      unevenWorkload: workloadAdj.updatedWeight,
      roomChange: roomAdj.updatedWeight,
    ).clamped();

    return (
      weights: adapted,
      adjustments: [gapAdj, consecAdj, workloadAdj, roomAdj],
    );
  }

  AdaptiveAIOutput analyzeAndImprove({
    required SchedulingInput input,
    required String generationId,
    required List<TimetableEntry> currentEntries,
    required PenaltyWeights baselineWeights,
    required OptimizationEngine optimizationEngine,
    required BacktrackingScheduler scheduler,
    required bool currentIsComplete,
    void Function(String message, double progress)? onProgress,
  }) {
    onProgress?.call('Analyzing soft-constraint violation profile...', 0.86);

    final beforeStd = optimizationEngine.evaluate(
      input: input,
      entries: currentEntries,
      weights: baselineWeights,
    );

    final adaptResult = adaptWeights(
      currentWeights: baselineWeights,
      breakdown: beforeStd,
    );
    final adaptedWeights = adaptResult.weights;

    var bestEntries = List<TimetableEntry>.from(currentEntries);
    var bestStd = beforeStd;
    var adopted = false;
    var candidatesEvaluated = 0;
    final extraHistory = <FitnessStep>[];

    // Candidate 1: Re-optimize current valid schedule using adapted weights.
    if (currentEntries.length >= 2) {
      candidatesEvaluated++;
      onProgress?.call(
        'Adaptive AI: testing adapted-weight local search candidate...',
        0.90,
      );
      final optCand = optimizationEngine.optimize(
        input: input,
        initialEntries: currentEntries,
        weights: adaptedWeights,
        maxIterations: max(180, input.config.maxOptimizationIterations ~/ 2),
        timeLimitMs: 1800,
        phaseLabel: 'Adaptive AI',
      );
      final candValidation = ConstraintValidator.validateTimetable(
        input: input,
        entries: optCand.entries,
      );
      final candStd = optimizationEngine.evaluate(
        input: input,
        entries: optCand.entries,
        weights: baselineWeights,
      );
      final preservesCompleteness =
          !currentIsComplete || candValidation.isComplete;

      if (preservesCompleteness &&
          candValidation.assignmentConflictCount == 0 &&
          candStd.totalPenalty < bestStd.totalPenalty - 1e-6) {
        bestEntries = optCand.entries;
        bestStd = candStd;
        adopted = true;
        extraHistory.add(
          FitnessStep(
            step: input.config.maxOptimizationIterations + 1,
            fitness: bestStd.fitnessScore,
            totalPenalty: bestStd.totalPenalty,
            phase: 'Adaptive AI',
            description: 'Adopted adapted-weight local search candidate',
          ),
        );
      }
    }

    // Candidate 2: Guided backtracking pass with adapted weights + day rotation.
    if (currentIsComplete && input.config.workingDays.length > 1) {
      candidatesEvaluated++;
      onProgress?.call(
        'Adaptive AI: testing guided MRV regeneration candidate...',
        0.94,
      );
      final guided = scheduler.solve(
        input: input,
        generationId: generationId,
        guidanceWeights: adaptedWeights,
        dayRotationOffset: 1,
        overrideMaxIterations: min(input.config.maxBacktrackIterations, 18000),
        overrideTimeLimitMs: min(input.config.timeLimitMs, 2200),
      );
      if (guided.isComplete) {
        final optGuided = optimizationEngine.optimize(
          input: input,
          initialEntries: guided.entries,
          weights: adaptedWeights,
          maxIterations: max(160, input.config.maxOptimizationIterations ~/ 2),
          timeLimitMs: 1500,
          phaseLabel: 'Adaptive Guided',
        );
        final candValidation = ConstraintValidator.validateTimetable(
          input: input,
          entries: optGuided.entries,
        );
        if (candValidation.isComplete) {
          final candStd = optimizationEngine.evaluate(
            input: input,
            entries: optGuided.entries,
            weights: baselineWeights,
          );
          if (candStd.totalPenalty < bestStd.totalPenalty - 1e-6) {
            bestEntries = optGuided.entries;
            bestStd = candStd;
            adopted = true;
            extraHistory.add(
              FitnessStep(
                step: input.config.maxOptimizationIterations + 2,
                fitness: bestStd.fitnessScore,
                totalPenalty: bestStd.totalPenalty,
                phase: 'Adaptive AI',
                description: 'Adopted guided MRV backtracking candidate',
              ),
            );
          }
        }
      }
    }

    final afterWeighted = optimizationEngine.evaluate(
      input: input,
      entries: bestEntries,
      weights: adaptedWeights,
    );

    final workloads = optimizationEngine.buildTeacherWorkloads(
      input: input,
      entries: bestEntries,
    );

    final recommendations = _buildRecommendations(
      input: input,
      breakdown: bestStd,
      workloads: workloads,
      currentIsComplete: currentIsComplete,
      adopted: adopted,
    );

    final gain = bestStd.fitnessScore - beforeStd.fitnessScore;
    final summary = adopted
        ? 'Adaptive heuristic evaluated $candidatesEvaluated candidate(s) with updated weights and improved standardized fitness by +${gain.toStringAsFixed(2)} pts (${beforeStd.fitnessScore.toStringAsFixed(2)} → ${bestStd.fitnessScore.toStringAsFixed(2)}) with zero new hard conflicts.'
        : 'Adaptive heuristic evaluated $candidatesEvaluated candidate(s) with updated weights; the baseline optimized timetable remained best (fitness ${beforeStd.fitnessScore.toStringAsFixed(2)}). Weight profile is ready for the next generation run.';

    return AdaptiveAIOutput(
      bestEntries: bestEntries,
      extraHistory: extraHistory,
      report: AdaptiveAIReport(
        baselineWeights: baselineWeights,
        adaptedWeights: adaptedWeights,
        adjustments: adaptResult.adjustments,
        beforeStandardized: beforeStd,
        afterStandardized: bestStd,
        afterWeighted: afterWeighted,
        candidateRunsEvaluated: candidatesEvaluated,
        adoptedImprovedCandidate: adopted,
        summary: summary,
        recommendations: recommendations,
      ),
    );
  }

  List<AdaptiveRecommendation> _buildRecommendations({
    required SchedulingInput input,
    required SoftPenaltyBreakdown breakdown,
    required List<TeacherWorkloadSummary> workloads,
    required bool currentIsComplete,
    required bool adopted,
  }) {
    final recs = <AdaptiveRecommendation>[];

    if (!currentIsComplete) {
      recs.add(
        const AdaptiveRecommendation(
          category: 'Feasibility',
          title: 'Resolve hard constraints before soft tuning',
          detail: 'Unscheduled lectures remain. Review room capacities, laboratory count, teacher weekly limits, or unavailable slots in the conflict report.',
          severity: 'high',
        ),
      );
    }

    if (breakdown.teacherGapCount > 0) {
      final worst = workloads.toList()
        ..sort((a, b) => b.gapCount.compareTo(a.gapCount));
      final top = worst.first;
      if (top.gapCount > 0) {
        recs.add(
          AdaptiveRecommendation(
            category: 'Teacher Gaps',
            title: 'Reduce idle gaps for ${top.teacherName}',
            detail:
                '${breakdown.teacherGapCount} total gap slot(s) detected; ${top.teacherName} accounts for ${top.gapCount}. Relaxing blocked morning/afternoon slots can improve compactness.',
            severity: breakdown.teacherGapCount >= 4 ? 'high' : 'medium',
          ),
        );
      }
    }

    if (breakdown.excessiveConsecutiveCount > 0) {
      final worst = workloads.toList()
        ..sort(
          (a, b) => b.excessiveConsecutiveCount.compareTo(
            a.excessiveConsecutiveCount,
          ),
        );
      final top = worst.first;
      recs.add(
        AdaptiveRecommendation(
          category: 'Faculty Fatigue',
          title: 'Break up long teaching blocks',
          detail:
              '${breakdown.excessiveConsecutiveCount} excessive consecutive slot(s) exceed the ${input.config.maxConsecutiveLectures}-slot limit (highest: ${top.teacherName}). Increase optimization iterations or widen daily slot choices.',
          severity: 'medium',
        ),
      );
    }

    if (breakdown.unevenWorkloadScore > 1.5) {
      recs.add(
        AdaptiveRecommendation(
          category: 'Workload Balance',
          title: 'Spread teaching loads evenly across days',
          detail:
              'Daily workload imbalance score is ${breakdown.unevenWorkloadScore.toStringAsFixed(2)}. Adding a working day or balancing teacher availability restrictions allows smoother distribution.',
          severity: breakdown.unevenWorkloadScore > 4.0 ? 'high' : 'medium',
        ),
      );
    }

    if (breakdown.totalRoomChangeCount > 0) {
      recs.add(
        AdaptiveRecommendation(
          category: 'Room Stability',
          title: 'Consolidate lectures into consistent rooms',
          detail:
              '${breakdown.teacherRoomChangeCount} teacher and ${breakdown.sectionRoomChangeCount} section room transitions occur on the same day. Adding rooms sized for the largest sections lowers forced room switches.',
          severity: 'low',
        ),
      );
    }

    if (recs.isEmpty) {
      recs.add(
        AdaptiveRecommendation(
          category: 'Optimal Balance',
          title: 'Strong schedule quality achieved',
          detail: adopted
              ? 'Adaptive refinement achieved a zero-penalty schedule across all tracked soft metrics.'
              : 'All tracked soft-constraint violations are already at zero with zero hard conflicts.',
          severity: 'info',
        ),
      );
    }

    return recs;
  }
}
