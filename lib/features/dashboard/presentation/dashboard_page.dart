import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/theme.dart';
import '../../../core/utils/time_utils.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/stat_card.dart';
import '../../../core/widgets/status_badge.dart';
import '../../scheduling/presentation/providers/app_providers.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appControllerProvider);
    final nav = ref.read(selectedDestinationProvider.notifier);
    final controller = ref.read(appControllerProvider.notifier);

    final labCount = state.classrooms.where((r) => r.isLab).length;
    final labCourseCount = state.courses.where((c) => c.isLab).length;
    final totalRequired = state.totalRequiredLectures;
    final scheduled = state.scheduledLectures;
    final latestFitness =
        state.activeBreakdown?.fitnessScore ??
        state.activeHistoryItem?.fitnessScore;
    final conflictCount = state.activeValidation?.conflictCount ?? 0;
    final hasSchedule = state.activeEntries.isNotEmpty;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: 'SmartSched AI Dashboard',
            subtitle: 'Constraint-based university timetable planning, optimization, and validation.',
            actions: [
              OutlinedButton.icon(
                onPressed: () async {
                  final ok = await showConfirmDialog(
                    context,
                    title: 'Reset to Sample Data?',
                    message: 'This replaces current teachers, courses, sections, rooms, and saved timetables with the default feasible university dataset.',
                    confirmLabel: 'Reset Data',
                  );
                  if (ok) {
                    await controller.resetToSampleData();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Sample university dataset restored.'),
                        ),
                      );
                    }
                  }
                },
                icon: const Icon(Icons.restore, size: 18),
                label: const Text('Reset Sample'),
              ),
              FilledButton.icon(
                onPressed: state.isGenerating
                    ? null
                    : () async {
                        nav.goTo(AppDestination.generator);
                        await controller.generateTimetable();
                      },
                icon: const Icon(Icons.auto_awesome, size: 18),
                label: Text(
                  state.isGenerating ? 'Generating...' : 'Generate Timetable',
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Primary resource stats grid
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 1000
                  ? 4
                  : constraints.maxWidth >= 560
                  ? 2
                  : 1;
              const spacing = 14.0;
              final itemWidth =
                  (constraints.maxWidth - (cols - 1) * spacing) / cols;

              final cards = [
                StatCard(
                  label: 'Faculty Members',
                  value: '${state.teachers.length}',
                  subtitle:
                      '${state.teachers.where((t) => t.unavailableSlotCount > 0).length} with availability limits',
                  icon: Icons.person_outline,
                  onTap: () => nav.goTo(AppDestination.teachers),
                ),
                StatCard(
                  label: 'Courses',
                  value: '${state.courses.length}',
                  subtitle: '$labCourseCount laboratory course(s)',
                  icon: Icons.menu_book_outlined,
                  iconColor: const Color(0xFF0F766E),
                  iconBg: const Color(0xFFCCFBF1).withValues(alpha: 0.6),
                  onTap: () => nav.goTo(AppDestination.courses),
                ),
                StatCard(
                  label: 'Student Sections',
                  value: '${state.sections.length}',
                  subtitle:
                      '${state.sections.fold<int>(0, (s, x) => s + x.studentCount)} total students',
                  icon: Icons.groups_outlined,
                  iconColor: const Color(0xFF4338CA),
                  iconBg: const Color(0xFFE0E7FF).withValues(alpha: 0.7),
                  onTap: () => nav.goTo(AppDestination.sections),
                ),
                StatCard(
                  label: 'Classrooms & Labs',
                  value: '${state.classrooms.length}',
                  subtitle:
                      '$labCount lab(s), ${state.classrooms.length - labCount} lecture room(s)',
                  icon: Icons.meeting_room_outlined,
                  iconColor: const Color(0xFFB45309),
                  iconBg: AppTheme.warningSoft,
                  onTap: () => nav.goTo(AppDestination.classrooms),
                ),
              ];

              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (final card in cards)
                    SizedBox(width: itemWidth, child: card),
                ],
              );
            },
          ),
          const SizedBox(height: 14),

          // Scheduling metrics strip
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 1000
                  ? 3
                  : constraints.maxWidth >= 560
                  ? 2
                  : 1;
              const spacing = 14.0;
              final itemWidth =
                  (constraints.maxWidth - (cols - 1) * spacing) / cols;

              final cards = [
                StatCard(
                  label: 'Required vs Scheduled Lectures',
                  value: hasSchedule
                      ? '$scheduled / $totalRequired'
                      : '0 / $totalRequired',
                  subtitle: hasSchedule
                      ? (scheduled == totalRequired
                            ? '100% of required lectures placed'
                            : '${totalRequired - scheduled} lecture(s) unscheduled')
                      : 'Run the generator to build a schedule',
                  icon: Icons.event_available_outlined,
                  iconColor: hasSchedule && scheduled == totalRequired
                      ? AppTheme.success
                      : AppTheme.info,
                  iconBg: hasSchedule && scheduled == totalRequired
                      ? AppTheme.successSoft
                      : AppTheme.infoSoft,
                  onTap: () => nav.goTo(AppDestination.generator),
                ),
                StatCard(
                  label: 'Latest Fitness Score',
                  value: latestFitness != null
                      ? latestFitness.toStringAsFixed(2)
                      : '—',
                  subtitle: state.activeBreakdown != null
                      ? 'Penalty: ${state.activeBreakdown!.totalPenalty.toStringAsFixed(2)} (100 / (1 + P))'
                      : 'Calculated after optimization',
                  icon: Icons.speed_outlined,
                  iconColor: AppTheme.royalBlue,
                  iconBg: AppTheme.skyTint,
                  onTap: () => nav.goTo(AppDestination.analytics),
                ),
                StatCard(
                  label: 'Hard-Constraint Conflicts',
                  value: hasSchedule ? '$conflictCount' : '—',
                  subtitle: hasSchedule
                      ? (conflictCount == 0
                            ? 'Independent validator passed'
                            : '$conflictCount violation(s) need attention')
                      : 'No active timetable yet',
                  icon: hasSchedule && conflictCount == 0
                      ? Icons.verified_outlined
                      : Icons.warning_amber_rounded,
                  iconColor: hasSchedule && conflictCount == 0
                      ? AppTheme.success
                      : (conflictCount > 0
                            ? AppTheme.danger
                            : AppTheme.textMuted),
                  iconBg: hasSchedule && conflictCount == 0
                      ? AppTheme.successSoft
                      : (conflictCount > 0
                            ? AppTheme.dangerSoft
                            : const Color(0xFFF1F5F9)),
                  onTap: () => nav.goTo(AppDestination.analytics),
                ),
              ];

              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (final card in cards)
                    SizedBox(width: itemWidth, child: card),
                ],
              );
            },
          ),
          const SizedBox(height: 22),

          // Lower 2-column area: History + System Readiness
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 900;
              final historyCard = _RecentHistoryCard(
                onOpenGenerator: () => nav.goTo(AppDestination.generator),
              );
              final readinessCard = _ReadinessCard(
                onOpenConfig: () => nav.goTo(AppDestination.config),
                onOpenCourses: () => nav.goTo(AppDestination.courses),
              );

              if (!wide) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    historyCard,
                    const SizedBox(height: 16),
                    readinessCard,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: historyCard),
                  const SizedBox(width: 16),
                  Expanded(flex: 2, child: readinessCard),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _RecentHistoryCard extends ConsumerWidget {
  final VoidCallback onOpenGenerator;
  const _RecentHistoryCard({required this.onOpenGenerator});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appControllerProvider);
    final controller = ref.read(appControllerProvider.notifier);
    final fmt = DateFormat('MMM d, HH:mm');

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
                    'Recent Generation History',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: onOpenGenerator,
                  child: const Text('Open Generator'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (state.history.isEmpty)
              EmptyStateView(
                icon: Icons.history_toggle_off,
                title: 'No timetables generated yet',
                message: 'Click "Generate Timetable" to run MRV backtracking, hard-constraint validation, optimization, and adaptive heuristic refinement.',
                action: FilledButton.icon(
                  onPressed: onOpenGenerator,
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Go to Generator'),
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: state.history.take(6).length,
                separatorBuilder: (_, _) => const Divider(height: 16),
                itemBuilder: (context, idx) {
                  final item = state.history[idx];
                  final isActive = item.id == state.activeGenerationId;
                  return InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () async {
                      await controller.loadGeneration(item.id);
                      onOpenGenerator();
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 4,
                        horizontal: 4,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: item.isComplete
                                  ? AppTheme.successSoft
                                  : AppTheme.warningSoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              item.isComplete
                                  ? Icons.check_circle_outline
                                  : Icons.warning_amber_rounded,
                              color: item.isComplete
                                  ? AppTheme.success
                                  : AppTheme.warning,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        item.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                    ),
                                    if (isActive) ...[
                                      const SizedBox(width: 6),
                                      const StatusBadge(
                                        label: 'ACTIVE',
                                        tone: BadgeTone.primary,
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${fmt.format(item.createdAt)} • ${item.scheduledLectures}/${item.requiredLectures} lectures • '
                                  '${item.visitedNodes} nodes • ${TimeUtils.formatDurationMs(item.elapsedMs)}',
                                  style: const TextStyle(
                                    color: AppTheme.textMuted,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                item.fitnessScore.toStringAsFixed(2),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  color: AppTheme.royalBlue,
                                ),
                              ),
                              const Text(
                                'fitness',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: AppTheme.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _ReadinessCard extends ConsumerWidget {
  final VoidCallback onOpenConfig;
  final VoidCallback onOpenCourses;

  const _ReadinessCard({
    required this.onOpenConfig,
    required this.onOpenCourses,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appControllerProvider);
    final config = state.config;
    final teachableSlots = config.totalTeachableSlotsPerWeek;
    final totalAssignedSlots = state.requirements.fold<int>(
      0,
      (sum, r) => sum + r.totalWeeklySlots,
    );
    final roomCapacitySlots = state.classrooms.length * teachableSlots;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Algorithm & Dataset Readiness',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 14),
            _infoRow(
              'Working Days',
              '${config.workingDays.length} days/week',
              Icons.calendar_today_outlined,
            ),
            const SizedBox(height: 10),
            _infoRow(
              'Daily Teaching Slots',
              '${config.teachableSlots.length} teaching • ${config.timeSlots.length - config.teachableSlots.length} break',
              Icons.schedule_outlined,
            ),
            const SizedBox(height: 10),
            _infoRow(
              'Weekly Lecture Demand',
              '$totalAssignedSlots slot-hours / $roomCapacitySlots room-hours',
              Icons.bar_chart_outlined,
            ),
            const SizedBox(height: 10),
            _infoRow(
              'Search Engine',
              config.enableForwardChecking
                  ? 'MRV + Backtracking + Forward Checking'
                  : 'MRV + Backtracking',
              Icons.account_tree_outlined,
            ),
            const SizedBox(height: 10),
            _infoRow(
              'Optimization',
              config.enableOptimization
                  ? 'Enabled (${config.maxOptimizationIterations} iters)'
                  : 'Disabled',
              Icons.tune,
            ),
            const SizedBox(height: 10),
            _infoRow(
              'Adaptive AI Heuristic',
              config.enableAdaptiveAI
                  ? 'Enabled (offline bounded)'
                  : 'Disabled',
              Icons.psychology_outlined,
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: onOpenConfig,
                  icon: const Icon(Icons.tune, size: 16),
                  label: const Text('Configure'),
                ),
                OutlinedButton.icon(
                  onPressed: onOpenCourses,
                  icon: const Icon(Icons.assignment_outlined, size: 16),
                  label: const Text('Assignments'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 17, color: AppTheme.royalBlue),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12.5,
              color: AppTheme.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
