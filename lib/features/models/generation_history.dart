import 'dart:convert';

import 'scheduling_result.dart';

class GenerationHistoryItem {
  final String id;
  final DateTime createdAt;
  final String label;
  final bool isComplete;
  final int requiredLectures;
  final int scheduledLectures;
  final int conflictCount;
  final double fitnessScore;
  final double initialFitnessScore;
  final double totalPenalty;
  final int visitedNodes;
  final int backtracks;
  final int iterations;
  final int elapsedMs;
  final String terminationReason;
  final String notes;
  final String? aiSummary;
  final String? weightsJson;

  const GenerationHistoryItem({
    required this.id,
    required this.createdAt,
    required this.label,
    required this.isComplete,
    required this.requiredLectures,
    required this.scheduledLectures,
    required this.conflictCount,
    required this.fitnessScore,
    required this.initialFitnessScore,
    required this.totalPenalty,
    required this.visitedNodes,
    required this.backtracks,
    required this.iterations,
    required this.elapsedMs,
    required this.terminationReason,
    this.notes = '',
    this.aiSummary,
    this.weightsJson,
  });

  factory GenerationHistoryItem.fromResult(
    SchedulingResult result, {
    String? notes,
  }) {
    return GenerationHistoryItem(
      id: result.generationId,
      createdAt: result.generatedAt,
      label: result.strategyLabel,
      isComplete: result.isComplete,
      requiredLectures: result.requiredLectures,
      scheduledLectures: result.scheduledLectures,
      conflictCount: result.validationReport.conflictCount,
      fitnessScore: result.finalBreakdown.fitnessScore,
      initialFitnessScore:
          result.initialBreakdown?.fitnessScore ??
          result.finalBreakdown.fitnessScore,
      totalPenalty: result.finalBreakdown.totalPenalty,
      visitedNodes: result.algorithmStats.visitedNodes,
      backtracks: result.algorithmStats.backtracks,
      iterations: result.algorithmStats.iterations,
      elapsedMs:
          result.algorithmStats.elapsedMs +
          (result.optimizationReport?.elapsedMs ?? 0),
      terminationReason: result.algorithmStats.terminationReason.label,
      notes:
          notes ??
          (result.isComplete
              ? 'All required lectures scheduled with zero hard-constraint violations.'
              : 'Partial schedule: ${result.scheduledLectures}/${result.requiredLectures} lectures placed.'),
      aiSummary: result.adaptiveAIReport?.summary,
      weightsJson: jsonEncode(result.finalBreakdown.weights.toJson()),
    );
  }

  Map<String, Object?> toMap() => {
    'id': id,
    'created_at': createdAt.toIso8601String(),
    'label': label,
    'is_complete': isComplete ? 1 : 0,
    'required_lectures': requiredLectures,
    'scheduled_lectures': scheduledLectures,
    'conflict_count': conflictCount,
    'fitness_score': fitnessScore,
    'initial_fitness_score': initialFitnessScore,
    'total_penalty': totalPenalty,
    'visited_nodes': visitedNodes,
    'backtracks': backtracks,
    'iterations': iterations,
    'elapsed_ms': elapsedMs,
    'termination_reason': terminationReason,
    'notes': notes,
    'ai_summary': aiSummary,
    'weights_json': weightsJson,
  };

  factory GenerationHistoryItem.fromMap(Map<String, Object?> map) {
    return GenerationHistoryItem(
      id: map['id'] as String,
      createdAt:
          DateTime.tryParse((map['created_at'] as String?) ?? '') ??
          DateTime.now(),
      label: (map['label'] as String?) ?? 'Generation Run',
      isComplete: ((map['is_complete'] as num?)?.toInt() ?? 0) == 1,
      requiredLectures: (map['required_lectures'] as num?)?.toInt() ?? 0,
      scheduledLectures: (map['scheduled_lectures'] as num?)?.toInt() ?? 0,
      conflictCount: (map['conflict_count'] as num?)?.toInt() ?? 0,
      fitnessScore: (map['fitness_score'] as num?)?.toDouble() ?? 0.0,
      initialFitnessScore:
          (map['initial_fitness_score'] as num?)?.toDouble() ?? 0.0,
      totalPenalty: (map['total_penalty'] as num?)?.toDouble() ?? 0.0,
      visitedNodes: (map['visited_nodes'] as num?)?.toInt() ?? 0,
      backtracks: (map['backtracks'] as num?)?.toInt() ?? 0,
      iterations: (map['iterations'] as num?)?.toInt() ?? 0,
      elapsedMs: (map['elapsed_ms'] as num?)?.toInt() ?? 0,
      terminationReason: (map['termination_reason'] as String?) ?? 'Unknown',
      notes: (map['notes'] as String?) ?? '',
      aiSummary: map['ai_summary'] as String?,
      weightsJson: map['weights_json'] as String?,
    );
  }
}
