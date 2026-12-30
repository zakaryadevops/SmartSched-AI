import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/utils/id_generator.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_badge.dart';
import '../../models/schedule_config.dart';
import '../../models/teacher.dart';
import '../../scheduling/presentation/providers/app_providers.dart';

class TeachersPage extends ConsumerWidget {
  const TeachersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appControllerProvider);
    final controller = ref.read(appControllerProvider.notifier);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: 'Teacher Management',
            subtitle: 'Manage faculty profiles, daily/weekly teaching caps, and slot availability.',
            actions: [
              FilledButton.icon(
                onPressed: () => _openTeacherDialog(
                  context,
                  config: state.config,
                  existing: state.teachers,
                  onSave: controller.saveTeacher,
                ),
                icon: const Icon(Icons.person_add_alt_1, size: 18),
                label: const Text('Add Teacher'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (state.teachers.isEmpty)
            Card(
              child: EmptyStateView(
                icon: Icons.person_outline,
                title: 'No faculty records yet',
                message: 'Add teachers and define their available slots before generating timetables.',
                action: FilledButton.icon(
                  onPressed: () => _openTeacherDialog(
                    context,
                    config: state.config,
                    existing: state.teachers,
                    onSave: controller.saveTeacher,
                  ),
                  icon: const Icon(Icons.add),
                  label: const Text('Add First Teacher'),
                ),
              ),
            )
          else
            Card(
              clipBehavior: Clip.antiAlias,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: MediaQuery.sizeOf(context).width > 1100
                        ? 820
                        : 680,
                  ),
                  child: DataTable(
                    columns: const [
                      DataColumn(label: Text('Faculty Member')),
                      DataColumn(label: Text('Department')),
                      DataColumn(label: Text('Daily / Weekly Limit')),
                      DataColumn(label: Text('Assigned Load')),
                      DataColumn(label: Text('Restrictions')),
                      DataColumn(label: Text('Actions')),
                    ],
                    rows: [
                      for (final teacher in state.teachers)
                        _buildRow(context, ref, teacher, state),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  DataRow _buildRow(
    BuildContext context,
    WidgetRef ref,
    Teacher teacher,
    AppDataState state,
  ) {
    final controller = ref.read(appControllerProvider.notifier);
    final assignedHours = state.requirements
        .where((r) => r.teacherId == teacher.id)
        .fold<int>(0, (sum, r) => sum + r.totalWeeklySlots);
    final overCap =
        teacher.maxWeeklyHours > 0 && assignedHours > teacher.maxWeeklyHours;

    return DataRow(
      cells: [
        DataCell(
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                teacher.name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              if (teacher.email.isNotEmpty)
                Text(
                  teacher.email,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppTheme.textMuted,
                  ),
                ),
            ],
          ),
        ),
        DataCell(Text(teacher.department)),
        DataCell(
          Text(
            '${teacher.maxDailyHours}h/day • ${teacher.maxWeeklyHours}h/week',
          ),
        ),
        DataCell(
          StatusBadge(
            label: '${assignedHours}h / ${teacher.maxWeeklyHours}h',
            tone: overCap ? BadgeTone.danger : BadgeTone.primary,
          ),
        ),
        DataCell(
          TextButton.icon(
            onPressed: () => _openAvailabilityDialog(
              context,
              teacher: teacher,
              config: state.config,
              onSave: controller.saveTeacher,
            ),
            icon: const Icon(Icons.event_busy_outlined, size: 16),
            label: Text(
              teacher.unavailableSlotCount == 0
                  ? 'All available'
                  : '${teacher.unavailableSlotCount} blocked',
            ),
          ),
        ),
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Edit Teacher',
                icon: const Icon(Icons.edit_outlined, size: 19),
                onPressed: () => _openTeacherDialog(
                  context,
                  config: state.config,
                  teacher: teacher,
                  existing: state.teachers,
                  onSave: controller.saveTeacher,
                ),
              ),
              IconButton(
                tooltip: 'Delete Teacher',
                icon: const Icon(
                  Icons.delete_outline,
                  size: 19,
                  color: AppTheme.danger,
                ),
                onPressed: () async {
                  final ok = await showConfirmDialog(
                    context,
                    title: 'Delete Teacher?',
                    message:
                        'Deleting ${teacher.name} will also remove their availability and linked course assignments.',
                  );
                  if (ok) {
                    await controller.deleteTeacher(teacher.id);
                  }
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _openTeacherDialog(
    BuildContext context, {
    required ScheduleConfig config,
    Teacher? teacher,
    required List<Teacher> existing,
    required Future<void> Function(Teacher) onSave,
  }) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: teacher?.name ?? '');
    final deptCtrl = TextEditingController(
      text: teacher?.department ?? 'Computer Science',
    );
    final emailCtrl = TextEditingController(text: teacher?.email ?? '');
    final dailyCtrl = TextEditingController(
      text: (teacher?.maxDailyHours ?? 4).toString(),
    );
    final weeklyCtrl = TextEditingController(
      text: (teacher?.maxWeeklyHours ?? 14).toString(),
    );

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(teacher == null ? 'Add Teacher' : 'Edit Teacher'),
        content: SizedBox(
          width: 440,
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Full Name *',
                      hintText: 'e.g., Dr. Ayesha Khan',
                    ),
                    validator: (v) {
                      final trimmed = v?.trim() ?? '';
                      if (trimmed.length < 3) {
                        return 'Enter a valid teacher name (min 3 characters).';
                      }
                      final dup = existing.any(
                        (t) =>
                            t.id != teacher?.id &&
                            t.name.toLowerCase() == trimmed.toLowerCase(),
                      );
                      if (dup) {
                        return 'A teacher with this name already exists.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: deptCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Department *',
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Department is required.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: emailCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      hintText: 'name@university.edu',
                    ),
                    validator: (v) {
                      final val = v?.trim() ?? '';
                      if (val.isNotEmpty && !val.contains('@')) {
                        return 'Enter a valid email address.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: dailyCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Max Daily Hrs *',
                          ),
                          validator: (v) {
                            final n = int.tryParse(v?.trim() ?? '');
                            if (n == null || n < 1 || n > 12) {
                              return '1–12 hrs';
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: weeklyCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Max Weekly Hrs *',
                          ),
                          validator: (v) {
                            final n = int.tryParse(v?.trim() ?? '');
                            final d = int.tryParse(dailyCtrl.text.trim()) ?? 1;
                            if (n == null || n < 1 || n > 48) {
                              return '1–48 hrs';
                            }
                            if (n < d) return '>= daily hrs';
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              final saved = Teacher(
                id: teacher?.id ?? IdGenerator.nextId('t'),
                name: nameCtrl.text.trim(),
                department: deptCtrl.text.trim(),
                email: emailCtrl.text.trim(),
                maxDailyHours: int.parse(dailyCtrl.text.trim()),
                maxWeeklyHours: int.parse(weeklyCtrl.text.trim()),
                availability: teacher?.availability ?? const [],
              );
              await onSave(saved);
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Save Teacher'),
          ),
        ],
      ),
    );
  }

  Future<void> _openAvailabilityDialog(
    BuildContext context, {
    required Teacher teacher,
    required ScheduleConfig config,
    required Future<void> Function(Teacher) onSave,
  }) async {
    final blocked = <String>{
      for (final a in teacher.availability)
        if (!a.isAvailable) '${a.day}|${a.slotIndex}',
    };
    final slots = config.teachableSlots;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text('Availability • ${teacher.name}'),
          content: SizedBox(
            width: 680,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tap cells to toggle availability. Red cells are blocked (unavailable) and strictly enforced as hard constraints.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columnSpacing: 12,
                    horizontalMargin: 8,
                    columns: [
                      const DataColumn(label: Text('Slot')),
                      for (final d in config.workingDays)
                        DataColumn(label: Text(d.substring(0, 3))),
                    ],
                    rows: [
                      for (final slot in slots)
                        DataRow(
                          cells: [
                            DataCell(
                              Text(
                                slot.label,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                            for (final day in config.workingDays)
                              DataCell(
                                InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () {
                                    final key = '$day|${slot.slotIndex}';
                                    setState(() {
                                      if (blocked.contains(key)) {
                                        blocked.remove(key);
                                      } else {
                                        blocked.add(key);
                                      }
                                    });
                                  },
                                  child: Container(
                                    width: 64,
                                    height: 32,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color:
                                          blocked.contains(
                                            '$day|${slot.slotIndex}',
                                          )
                                          ? AppTheme.dangerSoft
                                          : AppTheme.successSoft,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color:
                                            blocked.contains(
                                              '$day|${slot.slotIndex}',
                                            )
                                            ? AppTheme.danger.withValues(
                                                alpha: 0.4,
                                              )
                                            : AppTheme.success.withValues(
                                                alpha: 0.4,
                                              ),
                                      ),
                                    ),
                                    child: Icon(
                                      blocked.contains('$day|${slot.slotIndex}')
                                          ? Icons.block
                                          : Icons.check,
                                      size: 15,
                                      color:
                                          blocked.contains(
                                            '$day|${slot.slotIndex}',
                                          )
                                          ? AppTheme.danger
                                          : AppTheme.success,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => setState(() => blocked.clear()),
              child: const Text('Clear All'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final records = blocked.map((key) {
                  final parts = key.split('|');
                  return TeacherAvailability(
                    id: 'ta_${teacher.id}_${parts[0]}_${parts[1]}',
                    teacherId: teacher.id,
                    day: parts[0],
                    slotIndex: int.parse(parts[1]),
                    isAvailable: false,
                  );
                }).toList();
                await onSave(teacher.copyWith(availability: records));
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Save Availability'),
            ),
          ],
        ),
      ),
    );
  }
}
