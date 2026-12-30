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
import '../../../core/widgets/timetable_grid.dart';
import '../../models/scheduling_result.dart';
import '../../scheduling/presentation/providers/app_providers.dart';

enum _TimetableFilterMode { all, section, teacher, classroom }

class TimetableGeneratorPage extends ConsumerStatefulWidget {
  const TimetableGeneratorPage({super.key});

  @override
  ConsumerState<TimetableGeneratorPage> createState() =>
      _TimetableGeneratorPageState();
}

class _TimetableGeneratorPageState
    extends ConsumerState<TimetableGeneratorPage> {
  _TimetableFilterMode _filterMode = _TimetableFilterMode.section;
  String? _selectedEntityId;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appControllerProvider);
    final controller = ref.read(appControllerProvider.notifier);

    final courses = {for (final c in state.courses) c.id: c};
    final teachers = {for (final t in state.teachers) t.id: t};
    final sections = {for (final s in state.sections) s.id: s};
    final classrooms = {for (final r in state.classrooms) r.id: r};

    // Keep selected entity valid.
    String? activeEntityId = _selectedEntityId;
    if (_filterMode == _TimetableFilterMode.section) {
      if (activeEntityId == null || !sections.containsKey(activeEntityId)) {
        activeEntityId = state.sections.isNotEmpty
            ? state.sections.first.id
            : null;
      }
    } else if (_filterMode == _TimetableFilterMode.teacher) {
      if (activeEntityId == null || !teachers.containsKey(activeEntityId)) {
        activeEntityId = state.teachers.isNotEmpty
            ? state.teachers.first.id
            : null;
      }
    } else if (_filterMode == _TimetableFilterMode.classroom) {
      if (activeEntityId == null || !classrooms.containsKey(activeEntityId)) {
        activeEntityId = state.classrooms.isNotEmpty
            ? state.classrooms.first.id
            : null;
      }
    } else {
      activeEntityId = null;
    }

    final filteredEntries = state.activeEntries.where((e) {
      switch (_filterMode) {
        case _TimetableFilterMode.all:
          return true;
        case _TimetableFilterMode.section:
          return activeEntityId == null || e.sectionId == activeEntityId;
        case _TimetableFilterMode.teacher:
          return activeEntityId == null || e.teacherId == activeEntityId;
        case _TimetableFilterMode.classroom:
          return activeEntityId == null || e.classroomId == activeEntityId;
      }
    }).toList();

    final latest = state.latestResult;
    final validation = state.activeValidation;
    final isComplete = validation?.isComplete ?? false;
    final alreadySaved =
        state.latestResult != null &&
        state.history.any((h) => h.id == state.latestResult!.generationId);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: 'Timetable Generator',
            subtitle: 'Run MRV backtracking with forward checking, validate hard constraints, optimize, and compare generations.',
            actions: [
              if (state.activeEntries.isNotEmpty && !state.isGenerating)
                OutlinedButton.icon(
                  onPressed: () async {
                    final result = await controller.generateTimetable(
                      regenerateVariation: true,
                    );
                    if (result != null && context.mounted) {
                      _showResultSnack(context, result);
                    }
                  },
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Regenerate'),
                ),
              if (latest != null && !alreadySaved && !state.isGenerating)
                OutlinedButton.icon(
                  onPressed: () async {
                    await controller.saveLatestResult();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            latest.isComplete ? 'Complete timetable saved.' : 'Partial timetable saved to history (marked incomplete).',
                          ),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.save_outlined, size: 18),
                  label: const Text('Save Run'),
                ),
              FilledButton.icon(
                onPressed: state.isGenerating
                    ? null
                    : () async {
                        final result = await controller.generateTimetable();
                        if (result != null && context.mounted) {
                          _showResultSnack(context, result);
                        }
                      },
                icon: const Icon(Icons.auto_awesome, size: 18),
                label: Text(
                  state.isGenerating ? 'Solving...' : 'Generate Schedule',
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Live Progress Card
          if (state.isGenerating) ...[
            Card(
              color: AppTheme.skyTint,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2.2),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            state.generationStatus,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppTheme.navy,
                            ),
                          ),
                        ),
                        Text(
                          '${(state.generationProgress * 100).round()}%',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppTheme.royalBlue,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        minHeight: 7,
                        value: state.generationProgress > 0
                            ? state.generationProgress
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Honest status banner
          if (state.activeEntries.isNotEmpty || latest != null) ...[
            _StatusBanner(
              isComplete: isComplete,
              scheduled: state.activeEntries.length,
              requiredLectures: state.totalRequiredLectures,
              conflictCount: validation?.conflictCount ?? 0,
              fitness: state.activeBreakdown?.fitnessScore,
              terminationMessage:
                  latest?.algorithmStats.diagnosticMessage ??
                  (isComplete
                      ? 'Loaded saved complete timetable verified with zero hard-constraint violations.'
                      : 'Loaded timetable contains incomplete or conflicting assignments.'),
            ),
            const SizedBox(height: 16),
          ],

          // Algorithm Telemetry & Run Comparison
          if (latest != null) ...[
            _AlgorithmStatsStrip(stats: latest.algorithmStats),
            const SizedBox(height: 16),
          ],

          // Comparison vs previous & best saved run
          if (state.history.length >= 2 || state.previousResult != null) ...[
            _ComparisonCard(state: state),
            const SizedBox(height: 16),
          ],

          // Unscheduled lectures alert if any
          if (latest != null && latest.unscheduledTasks.isNotEmpty) ...[
            _UnscheduledPanel(unscheduled: latest.unscheduledTasks),
            const SizedBox(height: 16),
          ],

          // Timetable filter toolbar + grid
          if (state.activeEntries.isEmpty && !state.isGenerating)
            Card(
              child: EmptyStateView(
                icon: Icons.calendar_month_outlined,
                title: 'Ready to generate a university timetable',
                message: 'Click "Generate Schedule" to execute MRV variable selection, forward checking, recursive backtracking, independent hard-constraint validation, local search optimization, and adaptive AI tuning.',
                action: FilledButton.icon(
                  onPressed: () async {
                    final result = await controller.generateTimetable();
                    if (result != null && context.mounted) {
                      _showResultSnack(context, result);
                    }
                  },
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Run Scheduler Now'),
                ),
              ),
            )
          else if (state.activeEntries.isNotEmpty) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SegmentedButton<_TimetableFilterMode>(
                      segments: const [
                        ButtonSegment(
                          value: _TimetableFilterMode.all,
                          label: Text('All'),
                        ),
                        ButtonSegment(
                          value: _TimetableFilterMode.section,
                          label: Text('Section'),
                        ),
                        ButtonSegment(
                          value: _TimetableFilterMode.teacher,
                          label: Text('Teacher'),
                        ),
                        ButtonSegment(
                          value: _TimetableFilterMode.classroom,
                          label: Text('Room'),
                        ),
                      ],
                      selected: {_filterMode},
                      onSelectionChanged: (s) {
                        setState(() {
                          _filterMode = s.first;
                          _selectedEntityId = null;
                        });
                      },
                    ),
                    if (_filterMode == _TimetableFilterMode.section &&
                        state.sections.isNotEmpty)
                      SizedBox(
                        width: 240,
                        child: DropdownButtonFormField<String>(
                          initialValue: activeEntityId,
                          decoration: const InputDecoration(
                            labelText: 'Select Section',
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                          ),
                          items: [
                            for (final s in state.sections)
                              DropdownMenuItem(
                                value: s.id,
                                child: Text('${s.code} (${s.studentCount})'),
                              ),
                          ],
                          onChanged: (v) =>
                              setState(() => _selectedEntityId = v),
                        ),
                      ),
                    if (_filterMode == _TimetableFilterMode.teacher &&
                        state.teachers.isNotEmpty)
                      SizedBox(
                        width: 250,
                        child: DropdownButtonFormField<String>(
                          initialValue: activeEntityId,
                          decoration: const InputDecoration(
                            labelText: 'Select Teacher',
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                          ),
                          items: [
                            for (final t in state.teachers)
                              DropdownMenuItem(
                                value: t.id,
                                child: Text(t.name),
                              ),
                          ],
                          onChanged: (v) =>
                              setState(() => _selectedEntityId = v),
                        ),
                      ),
                    if (_filterMode == _TimetableFilterMode.classroom &&
                        state.classrooms.isNotEmpty)
                      SizedBox(
                        width: 240,
                        child: DropdownButtonFormField<String>(
                          initialValue: activeEntityId,
                          decoration: const InputDecoration(
                            labelText: 'Select Classroom',
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                          ),
                          items: [
                            for (final r in state.classrooms)
                              DropdownMenuItem(
                                value: r.id,
                                child: Text('${r.code} (${r.type.label})'),
                              ),
                          ],
                          onChanged: (v) =>
                              setState(() => _selectedEntityId = v),
                        ),
                      ),
                    StatusBadge(
                      label: '${filteredEntries.length} lecture(s) shown',
                      tone: BadgeTone.primary,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            TimetableGrid(
              config: state.config,
              entries: filteredEntries,
              courses: courses,
              teachers: teachers,
              sections: sections,
              classrooms: classrooms,
              showSectionBadge: _filterMode != _TimetableFilterMode.section,
              showTeacherName: _filterMode != _TimetableFilterMode.teacher,
              showRoomCode: _filterMode != _TimetableFilterMode.classroom,
            ),
          ],

          // Saved History Table
          if (state.history.isNotEmpty) ...[
            const SizedBox(height: 22),
            _SavedHistorySection(state: state),
          ],
        ],
      ),
    );
  }

  void _showResultSnack(BuildContext context, SchedulingResult result) {
    final msg = result.isComplete
        ? 'Complete timetable solved & saved! Fitness: ${result.finalBreakdown.fitnessScore.toStringAsFixed(2)} (${result.algorithmStats.visitedNodes} nodes, ${result.algorithmStats.backtracks} backtracks).'
        : 'Partial timetable only (${result.scheduledLectures}/${result.requiredLectures}). ${result.algorithmStats.terminationReason.label}.';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: result.isComplete
            ? AppTheme.success
            : AppTheme.warning,
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  final bool isComplete;
  final int scheduled;
  final int requiredLectures;
  final int conflictCount;
  final double? fitness;
  final String terminationMessage;

  const _StatusBanner({
    required this.isComplete,
    required this.scheduled,
    required this.requiredLectures,
    required this.conflictCount,
    required this.fitness,
    required this.terminationMessage,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isComplete ? AppTheme.successSoft : AppTheme.warningSoft;
    final fg = isComplete ? AppTheme.success : AppTheme.warning;
    final title = isComplete
        ? 'Complete Valid Timetable'
        : 'Incomplete / Partial Timetable — Review Required';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: fg.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isComplete ? Icons.verified_rounded : Icons.warning_amber_rounded,
            color: fg,
            size: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                    color: fg,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  terminationMessage,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              StatusBadge(
                label: '$scheduled / $requiredLectures Scheduled',
                tone: isComplete ? BadgeTone.success : BadgeTone.warning,
              ),
              StatusBadge(
                label: '$conflictCount Conflict(s)',
                tone: conflictCount == 0 ? BadgeTone.success : BadgeTone.danger,
              ),
              if (fitness != null)
                StatusBadge(
                  label: 'Fitness ${fitness!.toStringAsFixed(2)}',
                  tone: BadgeTone.primary,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AlgorithmStatsStrip extends StatelessWidget {
  final AlgorithmStats stats;
  const _AlgorithmStatsStrip({required this.stats});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 960
            ? 4
            : constraints.maxWidth >= 520
            ? 2
            : 1;
        const spacing = 12.0;
        final w = (constraints.maxWidth - (cols - 1) * spacing) / cols;
        final items = [
          StatCard(
            label: 'Visited Nodes',
            value: '${stats.visitedNodes}',
            subtitle: 'Peak depth: ${stats.peakDepth}',
            icon: Icons.hub_outlined,
          ),
          StatCard(
            label: 'Backtracks',
            value: '${stats.backtracks}',
            subtitle: '${stats.domainWipeouts} domain wipeout(s)',
            icon: Icons.undo_outlined,
            iconColor: AppTheme.warning,
            iconBg: AppTheme.warningSoft,
          ),
          StatCard(
            label: 'MRV & Pruning',
            value: '${stats.mrvSelections}',
            subtitle: '${stats.forwardCheckPrunings} FC prunings',
            icon: Icons.filter_alt_outlined,
            iconColor: const Color(0xFF0F766E),
            iconBg: const Color(0xFFCCFBF1).withValues(alpha: 0.6),
          ),
          StatCard(
            label: 'Search Time',
            value: TimeUtils.formatDurationMs(stats.elapsedMs),
            subtitle: '${stats.iterations} iterations',
            icon: Icons.timer_outlined,
            iconColor: const Color(0xFF4338CA),
            iconBg: const Color(0xFFE0E7FF).withValues(alpha: 0.7),
          ),
        ];
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [for (final item in items) SizedBox(width: w, child: item)],
        );
      },
    );
  }
}

class _ComparisonCard extends StatelessWidget {
  final AppDataState state;
  const _ComparisonCard({required this.state});

  @override
  Widget build(BuildContext context) {
    final best = state.bestHistoryItem;
    final currentFitness = state.activeBreakdown?.fitnessScore;
    final prevFitness =
        state.previousResult?.finalBreakdown.fitnessScore ??
        (state.history.length >= 2 ? state.history[1].fitnessScore : null);

    final diffVsPrev = (currentFitness != null && prevFitness != null)
        ? currentFitness - prevFitness
        : null;
    final diffVsBest = (currentFitness != null && best != null)
        ? currentFitness - best.fitnessScore
        : null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          spacing: 24,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.compare_arrows, color: AppTheme.royalBlue, size: 20),
                SizedBox(width: 8),
                Text(
                  'Run Comparison',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
              ],
            ),
            if (currentFitness != null)
              Text(
                'Active Fitness: ${currentFitness.toStringAsFixed(2)}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            if (diffVsPrev != null)
              StatusBadge(
                label:
                    'vs Previous: ${diffVsPrev >= 0 ? '+' : ''}${diffVsPrev.toStringAsFixed(2)}',
                tone: diffVsPrev >= 0 ? BadgeTone.success : BadgeTone.warning,
              ),
            if (best != null)
              StatusBadge(
                label:
                    'Best Saved: ${best.fitnessScore.toStringAsFixed(2)} (${diffVsBest == null || diffVsBest.abs() < 0.01 ? 'Current Best' : diffVsBest.toStringAsFixed(2)})',
                tone: BadgeTone.primary,
              ),
          ],
        ),
      ),
    );
  }
}

class _UnscheduledPanel extends StatelessWidget {
  final List<UnscheduledTaskInfo> unscheduled;
  const _UnscheduledPanel({required this.unscheduled});

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AppTheme.danger.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.error_outline,
                  color: AppTheme.danger,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  'Unscheduled Lectures (${unscheduled.length})',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppTheme.danger,
                    fontSize: 14.5,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (final task in unscheduled)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    StatusBadge(label: task.courseCode, tone: BadgeTone.danger),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${task.courseName} • ${task.sectionCode} • ${task.teacherName} (Lecture #${task.lectureNumber})',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                            ),
                          ),
                          Text(
                            task.reason,
                            style: const TextStyle(
                              color: AppTheme.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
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

class _SavedHistorySection extends ConsumerWidget {
  final AppDataState state;
  const _SavedHistorySection({required this.state});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(appControllerProvider.notifier);
    final fmt = DateFormat('MMM d, yyyy HH:mm');

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(18, 16, 18, 10),
            child: Text(
              'Saved Generation History',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: const [
                DataColumn(label: Text('Run')),
                DataColumn(label: Text('Status')),
                DataColumn(label: Text('Lectures')),
                DataColumn(label: Text('Fitness')),
                DataColumn(label: Text('Nodes / BT')),
                DataColumn(label: Text('Time')),
                DataColumn(label: Text('Actions')),
              ],
              rows: [
                for (final item in state.history)
                  DataRow(
                    selected: item.id == state.activeGenerationId,
                    cells: [
                      DataCell(
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.label,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              fmt.format(item.createdAt),
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppTheme.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      DataCell(
                        StatusBadge(
                          label: item.isComplete ? 'Complete' : 'Partial',
                          tone: item.isComplete
                              ? BadgeTone.success
                              : BadgeTone.warning,
                        ),
                      ),
                      DataCell(
                        Text(
                          '${item.scheduledLectures}/${item.requiredLectures}',
                        ),
                      ),
                      DataCell(
                        Text(
                          item.fitnessScore.toStringAsFixed(2),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppTheme.royalBlue,
                          ),
                        ),
                      ),
                      DataCell(
                        Text('${item.visitedNodes} / ${item.backtracks}'),
                      ),
                      DataCell(
                        Text(TimeUtils.formatDurationMs(item.elapsedMs)),
                      ),
                      DataCell(
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextButton(
                              onPressed: item.id == state.activeGenerationId
                                  ? null
                                  : () => controller.loadGeneration(item.id),
                              child: Text(
                                item.id == state.activeGenerationId
                                    ? 'Active'
                                    : 'Load',
                              ),
                            ),
                            IconButton(
                              tooltip: 'Delete saved run',
                              icon: const Icon(
                                Icons.delete_outline,
                                size: 18,
                                color: AppTheme.danger,
                              ),
                              onPressed: () async {
                                final ok = await showConfirmDialog(
                                  context,
                                  title: 'Delete Generation?',
                                  message: 'Remove this saved generation and its timetable entries from SQLite?',
                                );
                                if (ok) {
                                  await controller.deleteGeneration(item.id);
                                }
                              },
                            ),
                          ],
                        ),
                      ),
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
