import '../../../core/utils/id_generator.dart';
import '../../models/schedule_config.dart';
import '../../models/scheduling_result.dart';
import '../../models/timetable_entry.dart';
import 'adaptive_ai_engine.dart';
import 'backtracking_scheduler.dart';
import 'constraint_validator.dart';
import 'optimization_engine.dart';
import 'scheduling_models.dart';

class SchedulingPipelineRequest {
  final SchedulingInput input;
  final PenaltyWeights? overrideWeights;
  final int dayRotationOffset;
  final String strategyLabel;

  const SchedulingPipelineRequest({
    required this.input,
    this.overrideWeights,
    this.dayRotationOffset = 0,
    this.strategyLabel = 'MRV + Backtracking + Optimization',
  });
}

/// Orchestrates the complete scheduling pipeline:
/// 1. Backtracking + MRV (+ Forward Checking)
/// 2. Independent Hard-Constraint Validation
/// 3. Weighted Soft-Constraint Optimization (strictly hard-constraint preserving)
/// 4. Offline Adaptive Heuristic AI Refinement (optional)
/// 5. Final Independent Hard-Constraint Validation + Workload Analytics
class SchedulingCoordinator {
  final BacktrackingScheduler _scheduler;
  final OptimizationEngine _optimizer;
  final AdaptiveAIEngine _adaptiveAI;

  const SchedulingCoordinator({
    this._scheduler = const BacktrackingScheduler(),
    this._optimizer = const OptimizationEngine(),
    this._adaptiveAI = const AdaptiveAIEngine(),
  });

  SchedulingResult runPipeline(
    SchedulingPipelineRequest request, {
    void Function(String message, double progress)? onProgress,
  }) {
    final input = request.input;
    final config = input.config;
    final weights = (request.overrideWeights ?? config.penaltyWeights)
        .clamped();
    final generationId = IdGenerator.nextId('gen');
    final generatedAt = DateTime.now();

    // Stage 1: Genuine CSP backtracking with MRV.
    final btOutput = _scheduler.solve(
      input: input,
      generationId: generationId,
      guidanceWeights: request.dayRotationOffset > 0 ? weights : null,
      dayRotationOffset: request.dayRotationOffset,
      onProgress: onProgress,
    );

    var bestEntries = List<TimetableEntry>.from(btOutput.entries);
    final initialBreakdown = _optimizer.evaluate(
      input: input,
      entries: bestEntries,
      weights: weights,
    );

    // Stage 2: Optimize soft constraints (only when entries exist & enabled).
    OptimizationReport? optReport;
    if (config.enableOptimization && bestEntries.length >= 2) {
      onProgress?.call('Running soft-constraint local search...', 0.68);
      final optOutput = _optimizer.optimize(
        input: input,
        initialEntries: bestEntries,
        weights: weights,
        onProgress: onProgress,
      );

      // Verify optimization never introduced a hard constraint violation.
      final postOptValidation = ConstraintValidator.validateTimetable(
        input: input,
        entries: optOutput.entries,
      );
      final maintainsValidity = btOutput.isComplete
          ? postOptValidation.isComplete
          : postOptValidation.assignmentConflictCount == 0 &&
                optOutput.entries.length >= bestEntries.length;

      if (maintainsValidity) {
        bestEntries = optOutput.entries;
        optReport = optOutput.report;
      }
    }

    // Stage 3: Offline Adaptive Heuristic AI analysis & candidate improvement.
    AdaptiveAIReport? aiReport;
    if (config.enableAdaptiveAI && bestEntries.isNotEmpty) {
      final aiOutput = _adaptiveAI.analyzeAndImprove(
        input: input,
        generationId: generationId,
        currentEntries: bestEntries,
        baselineWeights: weights,
        optimizationEngine: _optimizer,
        scheduler: _scheduler,
        currentIsComplete: btOutput.isComplete,
        onProgress: onProgress,
      );

      final postAiValidation = ConstraintValidator.validateTimetable(
        input: input,
        entries: aiOutput.bestEntries,
      );
      final maintainsValidity = btOutput.isComplete
          ? postAiValidation.isComplete
          : postAiValidation.assignmentConflictCount == 0 &&
                aiOutput.bestEntries.length >= bestEntries.length;

      if (maintainsValidity) {
        bestEntries = aiOutput.bestEntries;
        aiReport = aiOutput.report;
        if (optReport != null && aiOutput.extraHistory.isNotEmpty) {
          optReport = OptimizationReport(
            initialBreakdown: optReport.initialBreakdown,
            finalBreakdown: _optimizer.evaluate(
              input: input,
              entries: bestEntries,
              weights: weights,
            ),
            iterationsRun: optReport.iterationsRun,
            acceptedMoves:
                optReport.acceptedMoves +
                (aiReport.adoptedImprovedCandidate ? 1 : 0),
            elapsedMs: optReport.elapsedMs,
            fitnessHistory: [
              ...optReport.fitnessHistory,
              ...aiOutput.extraHistory,
            ],
          );
        }
      }
    }

    // Stage 4: Mandatory independent final hard-constraint verification.
    onProgress?.call('Running independent hard-constraint validator...', 0.98);
    final finalValidation = ConstraintValidator.validateTimetable(
      input: input,
      entries: bestEntries,
    );

    final finalBreakdown = _optimizer.evaluate(
      input: input,
      entries: bestEntries,
      weights: weights,
    );

    final workloads = _optimizer.buildTeacherWorkloads(
      input: input,
      entries: bestEntries,
    );

    onProgress?.call('Done', 1.0);

    return SchedulingResult(
      generationId: generationId,
      generatedAt: generatedAt,
      strategyLabel: request.strategyLabel,
      entries: bestEntries,
      unscheduledTasks: btOutput.unscheduledTasks,
      requiredLectures: input.totalRequiredLectures,
      algorithmStats: btOutput.stats,
      validationReport: finalValidation,
      initialBreakdown: initialBreakdown,
      finalBreakdown: finalBreakdown,
      optimizationReport: optReport,
      adaptiveAIReport: aiReport,
      teacherWorkloads: workloads,
    );
  }
}
