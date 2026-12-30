import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_badge.dart';
import '../../models/schedule_config.dart';
import '../../scheduling/presentation/providers/app_providers.dart';

class SchedulingConfigPage extends ConsumerStatefulWidget {
  const SchedulingConfigPage({super.key});

  @override
  ConsumerState<SchedulingConfigPage> createState() =>
      _SchedulingConfigPageState();
}

class _SchedulingConfigPageState extends ConsumerState<SchedulingConfigPage> {
  late ScheduleConfig _draft;
  bool _dirty = false;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _draft = ref.read(appControllerProvider).config;
      _initialized = true;
    }
  }

  void _update(ScheduleConfig next) {
    setState(() {
      _draft = next;
      _dirty = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = ref.read(appControllerProvider.notifier);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: 'Scheduling Configuration',
            subtitle: 'Configure working days, time slots, breaks, search budgets, and soft-constraint penalty weights.',
            actions: [
              OutlinedButton.icon(
                onPressed: () {
                  _update(ScheduleConfig.defaults());
                },
                icon: const Icon(Icons.restart_alt, size: 18),
                label: const Text('Defaults'),
              ),
              FilledButton.icon(
                onPressed: !_dirty
                    ? null
                    : () async {
                        if (_draft.workingDays.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Select at least one working day.'),
                            ),
                          );
                          return;
                        }
                        if (_draft.teachableSlots.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Keep at least one non-break teaching slot.',
                              ),
                            ),
                          );
                          return;
                        }
                        await controller.saveConfig(_draft);
                        setState(() => _dirty = false);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Configuration saved to SQLite.'),
                            ),
                          );
                        }
                      },
                icon: const Icon(Icons.save_outlined, size: 18),
                label: const Text('Save Changes'),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Working Days
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Working Days',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Select the days available for university lectures.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final day in AppConstants.allWeekDays)
                        FilterChip(
                          label: Text(day),
                          selected: _draft.workingDays.contains(day),
                          onSelected: (selected) {
                            final next = List<String>.from(_draft.workingDays);
                            if (selected) {
                              if (!next.contains(day)) next.add(day);
                              next.sort(
                                (a, b) => AppConstants.allWeekDays
                                    .indexOf(a)
                                    .compareTo(
                                      AppConstants.allWeekDays.indexOf(b),
                                    ),
                              );
                            } else {
                              next.remove(day);
                            }
                            _update(_draft.copyWith(workingDays: next));
                          },
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Time slots & breaks
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Daily Time Slots & Breaks',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Mark any slot as a break to prevent scheduling and exclude it from teacher gap counts.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: _addSlotDialog,
                        icon: const Icon(Icons.add, size: 17),
                        label: const Text('Add Slot'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  for (var i = 0; i < _draft.timeSlots.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    _buildSlotRow(_draft.timeSlots[i], i),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Algorithm budgets & toggles
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 880;
              final engineCard = _buildEngineBudgetCard();
              final weightsCard = _buildPenaltyWeightsCard();

              if (!wide) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    engineCard,
                    const SizedBox(height: 16),
                    weightsCard,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: engineCard),
                  const SizedBox(width: 16),
                  Expanded(child: weightsCard),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSlotRow(TimeSlotConfig slot, int listIdx) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
      leading: CircleAvatar(
        radius: 16,
        backgroundColor: slot.isBreak
            ? const Color(0xFFF1F5F9)
            : AppTheme.skyTint,
        child: Icon(
          slot.isBreak ? Icons.free_breakfast_outlined : Icons.schedule,
          size: 16,
          color: slot.isBreak ? AppTheme.textMuted : AppTheme.royalBlue,
        ),
      ),
      title: Text(
        'Slot ${slot.slotIndex + 1}: ${slot.label}',
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
      ),
      subtitle: slot.isBreak
          ? Text(slot.breakLabel ?? 'Break')
          : const Text('Teaching Slot'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          StatusBadge(
            label: slot.isBreak ? 'BREAK' : 'TEACH',
            tone: slot.isBreak ? BadgeTone.neutral : BadgeTone.primary,
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: () {
              final updated = List<TimeSlotConfig>.from(_draft.timeSlots);
              updated[listIdx] = slot.copyWith(
                isBreak: !slot.isBreak,
                breakLabel: !slot.isBreak ? 'Break' : null,
              );
              _update(_draft.copyWith(timeSlots: updated));
            },
            child: Text(slot.isBreak ? 'Set Teaching' : 'Set Break'),
          ),
          IconButton(
            tooltip: 'Remove Slot',
            icon: const Icon(Icons.delete_outline, size: 18),
            onPressed: _draft.timeSlots.length <= 2
                ? null
                : () {
                    final updated = List<TimeSlotConfig>.from(_draft.timeSlots)
                      ..removeAt(listIdx);
                    final reindexed = [
                      for (var i = 0; i < updated.length; i++)
                        updated[i].copyWith(slotIndex: i),
                    ];
                    _update(_draft.copyWith(timeSlots: reindexed));
                  },
          ),
        ],
      ),
    );
  }

  Widget _buildEngineBudgetCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Algorithm & Search Budget',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Forward Checking'),
              subtitle: const Text(
                'Prune conflicting future domains on every assignment.',
                style: TextStyle(fontSize: 12),
              ),
              value: _draft.enableForwardChecking,
              onChanged: (v) =>
                  _update(_draft.copyWith(enableForwardChecking: v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Weighted Local Search Optimization'),
              subtitle: const Text(
                'Improve soft constraints while preserving hard constraints.',
                style: TextStyle(fontSize: 12),
              ),
              value: _draft.enableOptimization,
              onChanged: (v) => _update(_draft.copyWith(enableOptimization: v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Adaptive AI Heuristic Engine'),
              subtitle: const Text(
                'Offline rule-based weight adaptation & candidate comparison.',
                style: TextStyle(fontSize: 12),
              ),
              value: _draft.enableAdaptiveAI,
              onChanged: (v) => _update(_draft.copyWith(enableAdaptiveAI: v)),
            ),
            const Divider(height: 20),
            _sliderRow(
              label: 'Max Consecutive Lectures',
              value: _draft.maxConsecutiveLectures.toDouble(),
              min: 1,
              max: 6,
              divisions: 5,
              valueLabel: '${_draft.maxConsecutiveLectures} slots',
              onChanged: (v) =>
                  _update(_draft.copyWith(maxConsecutiveLectures: v.round())),
            ),
            _sliderRow(
              label: 'Backtracking Iteration Limit',
              value: _draft.maxBacktrackIterations.toDouble().clamp(
                1000,
                100000,
              ),
              min: 1000,
              max: 100000,
              divisions: 19,
              valueLabel: '${_draft.maxBacktrackIterations}',
              onChanged: (v) =>
                  _update(_draft.copyWith(maxBacktrackIterations: v.round())),
            ),
            _sliderRow(
              label: 'Optimization Iterations',
              value: _draft.maxOptimizationIterations.toDouble().clamp(
                50,
                2000,
              ),
              min: 50,
              max: 2000,
              divisions: 39,
              valueLabel: '${_draft.maxOptimizationIterations}',
              onChanged: (v) => _update(
                _draft.copyWith(maxOptimizationIterations: v.round()),
              ),
            ),
            _sliderRow(
              label: 'Time Limit Budget',
              value: _draft.timeLimitMs.toDouble().clamp(1000, 20000),
              min: 1000,
              max: 20000,
              divisions: 19,
              valueLabel: '${(_draft.timeLimitMs / 1000).toStringAsFixed(1)} s',
              onChanged: (v) =>
                  _update(_draft.copyWith(timeLimitMs: v.round())),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPenaltyWeightsCard() {
    final w = _draft.penaltyWeights;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Soft-Constraint Penalty Weights',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            const Text(
              'Fitness = 100 / (1 + TotalPenalty). Hard constraints are never traded off against fitness.',
              style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 14),
            _sliderRow(
              label: 'Teacher Scheduling Gap (default 5.0)',
              value: w.teacherGap.clamp(
                PenaltyWeights.minTeacherGap,
                PenaltyWeights.maxTeacherGap,
              ),
              min: PenaltyWeights.minTeacherGap,
              max: PenaltyWeights.maxTeacherGap,
              divisions: 20,
              valueLabel: w.teacherGap.toStringAsFixed(1),
              onChanged: (v) => _update(
                _draft.copyWith(
                  penaltyWeights: w.copyWith(teacherGap: (v * 2).round() / 2),
                ),
              ),
            ),
            _sliderRow(
              label: 'Excessive Consecutive Classes (default 4.0)',
              value: w.excessiveConsecutive.clamp(
                PenaltyWeights.minExcessiveConsecutive,
                PenaltyWeights.maxExcessiveConsecutive,
              ),
              min: PenaltyWeights.minExcessiveConsecutive,
              max: PenaltyWeights.maxExcessiveConsecutive,
              divisions: 17,
              valueLabel: w.excessiveConsecutive.toStringAsFixed(1),
              onChanged: (v) => _update(
                _draft.copyWith(
                  penaltyWeights: w.copyWith(
                    excessiveConsecutive: (v * 2).round() / 2,
                  ),
                ),
              ),
            ),
            _sliderRow(
              label: 'Uneven Daily Workload (default 3.0)',
              value: w.unevenWorkload.clamp(
                PenaltyWeights.minUnevenWorkload,
                PenaltyWeights.maxUnevenWorkload,
              ),
              min: PenaltyWeights.minUnevenWorkload,
              max: PenaltyWeights.maxUnevenWorkload,
              divisions: 16,
              valueLabel: w.unevenWorkload.toStringAsFixed(1),
              onChanged: (v) => _update(
                _draft.copyWith(
                  penaltyWeights: w.copyWith(
                    unevenWorkload: (v * 2).round() / 2,
                  ),
                ),
              ),
            ),
            _sliderRow(
              label: 'Unnecessary Room Changes (default 2.0)',
              value: w.roomChange.clamp(
                PenaltyWeights.minRoomChange,
                PenaltyWeights.maxRoomChange,
              ),
              min: PenaltyWeights.minRoomChange,
              max: PenaltyWeights.maxRoomChange,
              divisions: 13,
              valueLabel: w.roomChange.toStringAsFixed(1),
              onChanged: (v) => _update(
                _draft.copyWith(
                  penaltyWeights: w.copyWith(roomChange: (v * 2).round() / 2),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _update(
                  _draft.copyWith(penaltyWeights: PenaltyWeights.defaults),
                ),
                icon: const Icon(Icons.restore, size: 16),
                label: const Text('Reset Penalty Weights'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sliderRow({
    required String label,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required String valueLabel,
    required ValueChanged<double> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              Text(
                valueLabel,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.royalBlue,
                ),
              ),
            ],
          ),
          Slider(
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Future<void> _addSlotDialog() async {
    final startCtrl = TextEditingController(text: '16:00');
    final endCtrl = TextEditingController(text: '17:00');
    var isBreak = false;
    final labelCtrl = TextEditingController(text: 'Break');

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Add Daily Time Slot'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: startCtrl,
                  decoration: const InputDecoration(labelText: 'Start (HH:MM)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: endCtrl,
                  decoration: const InputDecoration(labelText: 'End (HH:MM)'),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Break Slot'),
                  value: isBreak,
                  onChanged: (v) => setState(() => isBreak = v),
                ),
                if (isBreak)
                  TextField(
                    controller: labelCtrl,
                    decoration: const InputDecoration(labelText: 'Break Label'),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final start = startCtrl.text.trim();
                final end = endCtrl.text.trim();
                if (start.isEmpty || end.isEmpty) return;
                final updated = List<TimeSlotConfig>.from(_draft.timeSlots)
                  ..add(
                    TimeSlotConfig(
                      slotIndex: _draft.timeSlots.length,
                      startTime: start,
                      endTime: end,
                      isBreak: isBreak,
                      breakLabel: isBreak ? labelCtrl.text.trim() : null,
                    ),
                  );
                _update(_draft.copyWith(timeSlots: updated));
                Navigator.of(ctx).pop();
              },
              child: const Text('Add Slot'),
            ),
          ],
        ),
      ),
    );
  }
}
