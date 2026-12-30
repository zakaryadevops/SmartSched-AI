import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/stat_card.dart';
import '../../../core/widgets/status_badge.dart';
import '../../models/scheduling_result.dart';
import '../../scheduling/presentation/providers/app_providers.dart';

class AnalyticsPage extends ConsumerWidget {
  const AnalyticsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appControllerProvider);
    final nav = ref.read(selectedDestinationProvider.notifier);
    final controller = ref.read(appControllerProvider.notifier);

    final breakdown = state.activeBreakdown;
    final validation = state.activeValidation;
    final latest = state.latestResult;
    final aiReport = latest?.adaptiveAIReport;
    final optReport = latest?.optimizationReport;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: 'Optimization & AI Analytics',
            subtitle: 'Hard-constraint verification, soft penalty breakdown, faculty workload analysis, and adaptive heuristics.',
            actions: [
              if (aiReport != null)
                OutlinedButton.icon(
                  onPressed: () async {
                    await controller.applyAdaptedWeights(
                      aiReport.adaptedWeights,
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Adapted weights saved to Scheduling Configuration.',
                          ),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.auto_fix_high, size: 18),
                  label: const Text('Apply AI Weights'),
                ),
              FilledButton.icon(
                onPressed: state.isGenerating
                    ? null
                    : () async {
                        nav.goTo(AppDestination.generator);
                        await controller.generateTimetable(
                          regenerateVariation: state.activeEntries.isNotEmpty,
                        );
                      },
                icon: const Icon(Icons.play_arrow, size: 18),
                label: const Text('Re-Optimize'),
              ),
            ],
          ),
          const SizedBox(height: 20),

          if (state.activeEntries.isEmpty ||
              breakdown == null ||
              validation == null)
            Card(
              child: EmptyStateView(
                icon: Icons.analytics_outlined,
                title: 'No timetable analytics available yet',
                message: 'Generate a timetable first to inspect real fitness scores, hard-constraint validation, penalty charts, and adaptive AI insights.',
                action: FilledButton.icon(
                  onPressed: () => nav.goTo(AppDestination.generator),
                  icon: const Icon(Icons.auto_awesome),
                  label: const Text('Open Generator'),
                ),
              ),
            )
          else ...[
            // KPI summary strip
            LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth >= 960
                    ? 4
                    : constraints.maxWidth >= 520
                    ? 2
                    : 1;
                const spacing = 12.0;
                final w = (constraints.maxWidth - (cols - 1) * spacing) / cols;
                final cards = [
                  StatCard(
                    label: 'Fitness Score',
                    value: breakdown.fitnessScore.toStringAsFixed(2),
                    subtitle:
                        '100 / (1 + ${breakdown.totalPenalty.toStringAsFixed(2)})',
                    icon: Icons.speed_outlined,
                  ),
                  StatCard(
                    label: 'Hard Validation',
                    value: validation.isValid
                        ? 'PASS'
                        : '${validation.conflictCount} ERR',
                    subtitle:
                        '${validation.scheduledLectures}/${validation.requiredLectures} lectures verified',
                    icon: validation.isValid
                        ? Icons.verified_outlined
                        : Icons.error_outline,
                    iconColor: validation.isValid
                        ? AppTheme.success
                        : AppTheme.danger,
                    iconBg: validation.isValid
                        ? AppTheme.successSoft
                        : AppTheme.dangerSoft,
                  ),
                  StatCard(
                    label: 'Teacher Gaps',
                    value: '${breakdown.teacherGapCount}',
                    subtitle:
                        'Penalty: ${breakdown.teacherGapPenalty.toStringAsFixed(1)} (w=${breakdown.weights.teacherGap.toStringAsFixed(1)})',
                    icon: Icons.hourglass_empty_outlined,
                    iconColor: AppTheme.warning,
                    iconBg: AppTheme.warningSoft,
                  ),
                  StatCard(
                    label: 'Room Changes',
                    value: '${breakdown.totalRoomChangeCount}',
                    subtitle:
                        '${breakdown.teacherRoomChangeCount} teacher • ${breakdown.sectionRoomChangeCount} section',
                    icon: Icons.swap_horiz_outlined,
                    iconColor: const Color(0xFF0F766E),
                    iconBg: const Color(0xFFCCFBF1).withValues(alpha: 0.6),
                  ),
                ];
                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: [
                    for (final c in cards) SizedBox(width: w, child: c),
                  ],
                );
              },
            ),
            const SizedBox(height: 18),

            // Penalty Breakdown Chart + Hard-Constraint Validation Panel
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 900;
                final penaltyCard = _PenaltyBreakdownCard(breakdown: breakdown);
                final validationCard = _HardValidationCard(
                  validation: validation,
                );
                if (!wide) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      penaltyCard,
                      const SizedBox(height: 16),
                      validationCard,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: penaltyCard),
                    const SizedBox(width: 16),
                    Expanded(flex: 2, child: validationCard),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),

            // Optimization Convergence Curve
            if (optReport != null && optReport.fitnessHistory.isNotEmpty) ...[
              _ConvergenceChartCard(report: optReport),
              const SizedBox(height: 16),
            ],

            // Schedule Distribution + Teacher Workload Analysis
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 920;
                final distCard = _DailyDistributionCard(state: state);
                final workloadCard = _TeacherWorkloadChartCard(
                  workloads: state.activeWorkloads,
                );
                if (!wide) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      distCard,
                      const SizedBox(height: 16),
                      workloadCard,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 2, child: distCard),
                    const SizedBox(width: 16),
                    Expanded(flex: 3, child: workloadCard),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),

            // Adaptive AI Section
            if (aiReport != null) ...[
              _AdaptiveAICard(
                report: aiReport,
                onApplyWeights: () async {
                  await controller.applyAdaptedWeights(aiReport.adaptedWeights);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Adapted weights applied to config.'),
                      ),
                    );
                  }
                },
                onRunWithAdapted: state.isGenerating
                    ? null
                    : () async {
                        await controller.applyAdaptedWeights(
                          aiReport.adaptedWeights,
                        );
                        nav.goTo(AppDestination.generator);
                        await controller.generateTimetable(
                          overrideWeights: aiReport.adaptedWeights,
                          regenerateVariation: true,
                        );
                      },
              ),
              const SizedBox(height: 16),
            ],

            // Teacher workload breakdown table
            _TeacherWorkloadTable(
              days: state.config.workingDays,
              workloads: state.activeWorkloads,
            ),
          ],
        ],
      ),
    );
  }
}

class _PenaltyBreakdownCard extends StatelessWidget {
  final SoftPenaltyBreakdown breakdown;
  const _PenaltyBreakdownCard({required this.breakdown});

  @override
  Widget build(BuildContext context) {
    final maxVal = max(
      5.0,
      [
        breakdown.teacherGapPenalty,
        breakdown.excessiveConsecutivePenalty,
        breakdown.unevenWorkloadPenalty,
        breakdown.roomChangePenalty,
      ].reduce(max),
    );

    final bars = [
      ('Gaps', breakdown.teacherGapPenalty, const Color(0xFFD97706)),
      (
        'Consec.',
        breakdown.excessiveConsecutivePenalty,
        const Color(0xFFDC2626),
      ),
      ('Workload', breakdown.unevenWorkloadPenalty, const Color(0xFF1D4ED8)),
      ('Rooms', breakdown.roomChangePenalty, const Color(0xFF0F766E)),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Soft-Constraint Penalty Breakdown',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              'Total Penalty: ${breakdown.totalPenalty.toStringAsFixed(2)} → Fitness: ${breakdown.fitnessScore.toStringAsFixed(2)}',
              style: const TextStyle(
                fontSize: 12.5,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 220,
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: maxVal * 1.25,
                  borderData: FlBorderData(show: false),
                  gridData: FlGridData(
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) => const FlLine(
                      color: AppTheme.borderSubtle,
                      strokeWidth: 1,
                    ),
                  ),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 34,
                        getTitlesWidget: (v, _) => Text(
                          v.toStringAsFixed(0),
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (v, _) {
                          final idx = v.toInt();
                          if (idx < 0 || idx >= bars.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              bars[idx].$1,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < bars.length; i++)
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: bars[i].$2,
                            color: bars[i].$3,
                            width: 34,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(6),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                Text(
                  'Gaps: ${breakdown.teacherGapCount} × ${breakdown.weights.teacherGap.toStringAsFixed(1)} = ${breakdown.teacherGapPenalty.toStringAsFixed(1)}',
                  style: const TextStyle(fontSize: 11.5),
                ),
                Text(
                  'Consecutive: ${breakdown.excessiveConsecutiveCount} × ${breakdown.weights.excessiveConsecutive.toStringAsFixed(1)} = ${breakdown.excessiveConsecutivePenalty.toStringAsFixed(1)}',
                  style: const TextStyle(fontSize: 11.5),
                ),
                Text(
                  'Imbalance: ${breakdown.unevenWorkloadScore.toStringAsFixed(2)} × ${breakdown.weights.unevenWorkload.toStringAsFixed(1)} = ${breakdown.unevenWorkloadPenalty.toStringAsFixed(1)}',
                  style: const TextStyle(fontSize: 11.5),
                ),
                Text(
                  'Room Switches: ${breakdown.totalRoomChangeCount} × ${breakdown.weights.roomChange.toStringAsFixed(1)} = ${breakdown.roomChangePenalty.toStringAsFixed(1)}',
                  style: const TextStyle(fontSize: 11.5),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HardValidationCard extends StatelessWidget {
  final ValidationReport validation;
  const _HardValidationCard({required this.validation});

  @override
  Widget build(BuildContext context) {
    final checks = [
      (HardConstraintType.teacherOverlap, 'No teacher overlaps'),
      (HardConstraintType.classroomOverlap, 'No classroom overlaps'),
      (HardConstraintType.sectionOverlap, 'No section overlaps'),
      (HardConstraintType.classroomCapacity, 'Classroom capacity met'),
      (
        HardConstraintType.teacherAvailability,
        'Teacher availability respected',
      ),
      (HardConstraintType.labRoomRequired, 'Lab courses in lab rooms'),
      (HardConstraintType.teacherDailyLimit, 'Daily teaching hour caps'),
      (HardConstraintType.teacherWeeklyLimit, 'Weekly teaching hour caps'),
      (HardConstraintType.unscheduledLecture, 'All required lectures placed'),
    ];
    final counts = validation.countsByType;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Independent Hard Validator',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
                StatusBadge(
                  label: validation.isComplete ? 'ALL PASSED' : 'ISSUES FOUND',
                  tone: validation.isComplete
                      ? BadgeTone.success
                      : BadgeTone.danger,
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (final check in checks)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Icon(
                      (counts[check.$1] ?? 0) == 0
                          ? Icons.check_circle
                          : Icons.cancel,
                      size: 17,
                      color: (counts[check.$1] ?? 0) == 0
                          ? AppTheme.success
                          : AppTheme.danger,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        check.$2,
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ),
                    Text(
                      (counts[check.$1] ?? 0) == 0
                          ? 'OK'
                          : '${counts[check.$1]}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: (counts[check.$1] ?? 0) == 0
                            ? AppTheme.success
                            : AppTheme.danger,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ConvergenceChartCard extends StatelessWidget {
  final OptimizationReport report;
  const _ConvergenceChartCard({required this.report});

  @override
  Widget build(BuildContext context) {
    final spots = <FlSpot>[
      for (var i = 0; i < report.fitnessHistory.length; i++)
        FlSpot(i.toDouble(), report.fitnessHistory[i].fitness),
    ];
    final minY = max(
      0.0,
      report.fitnessHistory.map((e) => e.fitness).reduce(min) - 2,
    );
    final maxY = min(
      100.0,
      report.fitnessHistory.map((e) => e.fitness).reduce(max) + 2,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  'Optimization Convergence Curve',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                StatusBadge(
                  label:
                      '${report.acceptedMoves} accepted move(s) in ${report.iterationsRun} iters',
                  tone: BadgeTone.primary,
                ),
                StatusBadge(
                  label:
                      '${report.fitnessDelta >= 0 ? '+' : ''}${report.fitnessDelta.toStringAsFixed(2)} fitness gain',
                  tone: report.fitnessDelta > 0
                      ? BadgeTone.success
                      : BadgeTone.neutral,
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 190,
              child: LineChart(
                LineChartData(
                  minY: minY,
                  maxY: maxY > minY ? maxY : minY + 10,
                  gridData: FlGridData(
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) => const FlLine(
                      color: AppTheme.borderSubtle,
                      strokeWidth: 1,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        interval: max(1, (spots.length / 6).ceil()).toDouble(),
                        getTitlesWidget: (v, _) => Text(
                          '#${v.toInt()}',
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 38,
                        getTitlesWidget: (v, _) => Text(
                          v.toStringAsFixed(1),
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: spots,
                      isCurved: false,
                      color: AppTheme.royalBlue,
                      barWidth: 2.6,
                      dotData: FlDotData(show: spots.length <= 20),
                      belowBarData: BarAreaData(
                        show: true,
                        color: AppTheme.royalBlue.withValues(alpha: 0.1),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DailyDistributionCard extends StatelessWidget {
  final AppDataState state;
  const _DailyDistributionCard({required this.state});

  @override
  Widget build(BuildContext context) {
    final days = state.config.workingDays;
    final counts = <int>[
      for (final day in days)
        state.activeEntries.where((e) => e.day == day).length,
    ];
    final maxY = max(4.0, (counts.isEmpty ? 4 : counts.reduce(max)).toDouble());

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Schedule Distribution by Day',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 210,
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: maxY * 1.25,
                  borderData: FlBorderData(show: false),
                  gridData: FlGridData(
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) => const FlLine(
                      color: AppTheme.borderSubtle,
                      strokeWidth: 1,
                    ),
                  ),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        getTitlesWidget: (v, _) => Text(
                          v.toStringAsFixed(0),
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (v, _) {
                          final idx = v.toInt();
                          if (idx < 0 || idx >= days.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              days[idx].substring(0, 3),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < days.length; i++)
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: counts[i].toDouble(),
                            color: AppTheme.navySoft,
                            width: 26,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(6),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TeacherWorkloadChartCard extends StatelessWidget {
  final List<TeacherWorkloadSummary> workloads;
  const _TeacherWorkloadChartCard({required this.workloads});

  @override
  Widget build(BuildContext context) {
    final maxY = max(
      8.0,
      workloads.isEmpty
          ? 8.0
          : workloads
                .map((w) => max(w.assignedSlots, w.maxWeeklyHours))
                .reduce(max)
                .toDouble(),
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Expanded(
                  child: Text(
                    'Teacher Weekly Workload vs Cap',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
                StatusBadge(label: 'Assigned (hrs)', tone: BadgeTone.primary),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 210,
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: maxY * 1.15,
                  borderData: FlBorderData(show: false),
                  gridData: FlGridData(
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) => const FlLine(
                      color: AppTheme.borderSubtle,
                      strokeWidth: 1,
                    ),
                  ),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        getTitlesWidget: (v, _) => Text(
                          v.toStringAsFixed(0),
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (v, _) {
                          final idx = v.toInt();
                          if (idx < 0 || idx >= workloads.length) {
                            return const SizedBox.shrink();
                          }
                          final parts = workloads[idx].teacherName.split(' ');
                          final short = parts.length > 1
                              ? parts[1]
                              : parts.first;
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              short.length > 7 ? short.substring(0, 7) : short,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < workloads.length; i++)
                      BarChartGroupData(
                        x: i,
                        barsSpace: 3,
                        barRods: [
                          BarChartRodData(
                            toY: workloads[i].assignedSlots.toDouble(),
                            color: AppTheme.royalBlue,
                            width: 11,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4),
                            ),
                          ),
                          BarChartRodData(
                            toY: workloads[i].maxWeeklyHours.toDouble(),
                            color: const Color(0xFFCBD5E1),
                            width: 11,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdaptiveAICard extends StatelessWidget {
  final AdaptiveAIReport report;
  final VoidCallback onApplyWeights;
  final VoidCallback? onRunWithAdapted;

  const _AdaptiveAICard({
    required this.report,
    required this.onApplyWeights,
    required this.onRunWithAdapted,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Icon(
                  Icons.psychology_outlined,
                  color: AppTheme.royalBlue,
                  size: 24,
                ),
                const Text(
                  'Adaptive AI Engine (Offline Heuristic)',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                StatusBadge(
                  label: report.adoptedImprovedCandidate
                      ? 'IMPROVEMENT ADOPTED'
                      : 'BASELINE RETAINED',
                  tone: report.adoptedImprovedCandidate
                      ? BadgeTone.success
                      : BadgeTone.primary,
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Transparency note: This is a deterministic offline heuristic system — not a pretrained ML model. '
              'It analyzes soft-constraint violation shares, updates weights within safe [min, max] bounds, '
              're-evaluates candidate schedules using standardized baseline weights, and keeps only genuine improvements.',
              style: TextStyle(
                fontSize: 12,
                color: AppTheme.textMuted,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.skyTint,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                report.summary,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppTheme.navy,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Before vs After metrics row
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                StatusBadge(
                  label:
                      'Before Std Fitness: ${report.beforeStandardized.fitnessScore.toStringAsFixed(2)}',
                  tone: BadgeTone.neutral,
                ),
                StatusBadge(
                  label:
                      'After Std Fitness: ${report.afterStandardized.fitnessScore.toStringAsFixed(2)}',
                  tone: report.standardizedFitnessGain > 0
                      ? BadgeTone.success
                      : BadgeTone.primary,
                ),
                StatusBadge(
                  label:
                      'Penalty Delta: ${(-report.standardizedPenaltyReduction).toStringAsFixed(2)}',
                  tone: report.standardizedPenaltyReduction > 0
                      ? BadgeTone.success
                      : BadgeTone.neutral,
                ),
                StatusBadge(
                  label:
                      'Candidates Evaluated: ${report.candidateRunsEvaluated}',
                  tone: BadgeTone.info,
                ),
              ],
            ),
            const SizedBox(height: 16),

            const Text(
              'Bounded Weight Adjustments',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            for (final adj in report.adjustments)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppTheme.borderSubtle),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              adj.metric,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              adj.reason,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      StatusBadge(
                        label:
                            '${adj.previousWeight.toStringAsFixed(1)} → ${adj.updatedWeight.toStringAsFixed(1)}',
                        tone: adj.delta > 0
                            ? BadgeTone.warning
                            : (adj.delta < 0
                                  ? BadgeTone.info
                                  : BadgeTone.neutral),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 12),

            const Text(
              'Optimization Recommendations',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            for (final rec in report.recommendations)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      rec.severity == 'high'
                          ? Icons.priority_high
                          : rec.severity == 'medium'
                          ? Icons.lightbulb_outline
                          : Icons.info_outline,
                      size: 18,
                      color: rec.severity == 'high'
                          ? AppTheme.danger
                          : rec.severity == 'medium'
                          ? AppTheme.warning
                          : AppTheme.info,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: RichText(
                        text: TextSpan(
                          style: const TextStyle(
                            color: AppTheme.textPrimary,
                            fontSize: 12.5,
                            height: 1.35,
                          ),
                          children: [
                            TextSpan(
                              text: '${rec.title}: ',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            TextSpan(text: rec.detail),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: onApplyWeights,
                  icon: const Icon(Icons.save_outlined, size: 17),
                  label: const Text('Save Adapted Weights'),
                ),
                FilledButton.icon(
                  onPressed: onRunWithAdapted,
                  icon: const Icon(Icons.auto_awesome, size: 17),
                  label: const Text('Regenerate with Adapted Weights'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TeacherWorkloadTable extends StatelessWidget {
  final List<String> days;
  final List<TeacherWorkloadSummary> workloads;

  const _TeacherWorkloadTable({required this.days, required this.workloads});

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(18, 16, 18, 10),
            child: Text(
              'Faculty Workload & Quality Summary',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: [
                const DataColumn(label: Text('Teacher')),
                const DataColumn(label: Text('Load / Cap')),
                for (final d in days)
                  DataColumn(label: Text(d.substring(0, 3))),
                const DataColumn(label: Text('Gaps')),
                const DataColumn(label: Text('Consec.+')),
                const DataColumn(label: Text('Room Sw.')),
              ],
              rows: [
                for (final w in workloads)
                  DataRow(
                    cells: [
                      DataCell(
                        Text(
                          w.teacherName,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      DataCell(
                        Text('${w.assignedSlots}h / ${w.maxWeeklyHours}h'),
                      ),
                      for (final d in days)
                        DataCell(Text('${w.slotsPerDay[d] ?? 0}h')),
                      DataCell(Text('${w.gapCount}')),
                      DataCell(Text('${w.excessiveConsecutiveCount}')),
                      DataCell(Text('${w.roomChanges}')),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
