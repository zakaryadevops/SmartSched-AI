import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/utils/id_generator.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_badge.dart';
import '../../models/course.dart';
import '../../models/section.dart';
import '../../scheduling/presentation/providers/app_providers.dart';

class SectionsPage extends ConsumerWidget {
  const SectionsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appControllerProvider);
    final controller = ref.read(appControllerProvider.notifier);
    final courseMap = {for (final c in state.courses) c.id: c};
    final teacherMap = {for (final t in state.teachers) t.id: t};

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: 'Section Management',
            subtitle: 'Manage student cohorts, headcounts, and assigned courses per section.',
            actions: [
              FilledButton.icon(
                onPressed: () => _openSectionDialog(
                  context,
                  existing: state.sections,
                  onSave: controller.saveSection,
                ),
                icon: const Icon(Icons.group_add_outlined, size: 18),
                label: const Text('Add Section'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (state.sections.isEmpty)
            Card(
              child: EmptyStateView(
                icon: Icons.groups_outlined,
                title: 'No student sections yet',
                message: 'Add sections with student counts to enforce classroom capacity checks.',
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth >= 960 ? 2 : 1;
                const spacing = 16.0;
                final width =
                    (constraints.maxWidth - (cols - 1) * spacing) / cols;

                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: [
                    for (final section in state.sections)
                      SizedBox(
                        width: width,
                        child: _SectionCard(
                          section: section,
                          requirements: state.requirements
                              .where((r) => r.sectionId == section.id)
                              .toList(),
                          courseMap: courseMap,
                          teacherMap: teacherMap,
                          onEdit: () => _openSectionDialog(
                            context,
                            section: section,
                            existing: state.sections,
                            onSave: controller.saveSection,
                          ),
                          onDelete: () async {
                            final ok = await showConfirmDialog(
                              context,
                              title: 'Delete Section?',
                              message:
                                  'Deleting ${section.code} will also remove its course assignments and timetable entries.',
                            );
                            if (ok) {
                              await controller.deleteSection(section.id);
                            }
                          },
                          onAssignCourse: () => _openAssignCourseDialog(
                            context,
                            section: section,
                            state: state,
                            onSave: controller.saveRequirement,
                          ),
                          onDeleteRequirement: controller.deleteRequirement,
                        ),
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }

  Future<void> _openSectionDialog(
    BuildContext context, {
    StudentSection? section,
    required List<StudentSection> existing,
    required Future<void> Function(StudentSection) onSave,
  }) async {
    final formKey = GlobalKey<FormState>();
    final codeCtrl = TextEditingController(text: section?.code ?? '');
    final nameCtrl = TextEditingController(text: section?.name ?? '');
    final programCtrl = TextEditingController(text: section?.program ?? 'BSCS');
    final semCtrl = TextEditingController(
      text: (section?.semester ?? 4).toString(),
    );
    final countCtrl = TextEditingController(
      text: (section?.studentCount ?? 40).toString(),
    );

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(section == null ? 'Add Section' : 'Edit Section'),
        content: SizedBox(
          width: 440,
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: codeCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Section Code *',
                          hintText: 'BSCS-6B',
                        ),
                        validator: (v) {
                          final code = v?.trim() ?? '';
                          if (code.length < 2) return 'Required';
                          final dup = existing.any(
                            (s) =>
                                s.id != section?.id &&
                                s.code.toLowerCase() == code.toLowerCase(),
                          );
                          if (dup) return 'Duplicate code';
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: countCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Students *',
                        ),
                        validator: (v) {
                          final n = int.tryParse(v?.trim() ?? '');
                          if (n == null || n < 1 || n > 400) return '1–400';
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Section Name *',
                    hintText: 'CS Semester 6 - Section B',
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: programCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Program *',
                        ),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Required' : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: semCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Semester *',
                        ),
                        validator: (v) {
                          final n = int.tryParse(v?.trim() ?? '');
                          if (n == null || n < 1 || n > 12) return '1–12';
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
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              await onSave(
                StudentSection(
                  id: section?.id ?? IdGenerator.nextId('sec'),
                  code: codeCtrl.text.trim().toUpperCase(),
                  name: nameCtrl.text.trim(),
                  program: programCtrl.text.trim().toUpperCase(),
                  semester: int.parse(semCtrl.text.trim()),
                  studentCount: int.parse(countCtrl.text.trim()),
                ),
              );
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Save Section'),
          ),
        ],
      ),
    );
  }

  Future<void> _openAssignCourseDialog(
    BuildContext context, {
    required StudentSection section,
    required AppDataState state,
    required Future<void> Function(CourseRequirement) onSave,
  }) async {
    if (state.courses.isEmpty || state.teachers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Add at least one course and teacher first.'),
        ),
      );
      return;
    }

    var courseId = state.courses.first.id;
    var teacherId =
        state.courses.first.defaultTeacherId ?? state.teachers.first.id;
    final weeklyCtrl = TextEditingController(
      text: (state.courses.first.isLab ? 1 : 3).toString(),
    );
    var duration = state.courses.first.durationSlots;
    String? error;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text('Assign Course • ${section.code}'),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: courseId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Course'),
                  items: [
                    for (final c in state.courses)
                      DropdownMenuItem(
                        value: c.id,
                        child: Text(
                          '${c.code} — ${c.name}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) {
                    if (v == null) return;
                    final c = state.courses.firstWhere((x) => x.id == v);
                    setState(() {
                      courseId = v;
                      duration = c.durationSlots;
                      if (c.defaultTeacherId != null &&
                          state.teachers.any(
                            (t) => t.id == c.defaultTeacherId,
                          )) {
                        teacherId = c.defaultTeacherId!;
                      }
                      error = null;
                    });
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: teacherId,
                  decoration: const InputDecoration(labelText: 'Teacher'),
                  items: [
                    for (final t in state.teachers)
                      DropdownMenuItem(value: t.id, child: Text(t.name)),
                  ],
                  onChanged: (v) => setState(() {
                    teacherId = v ?? teacherId;
                    error = null;
                  }),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: weeklyCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Weekly Lectures (1–10)',
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    error!,
                    style: const TextStyle(
                      color: AppTheme.danger,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final weekly = int.tryParse(weeklyCtrl.text.trim());
                if (weekly == null || weekly < 1 || weekly > 10) {
                  setState(
                    () => error = 'Enter weekly lectures between 1 and 10.',
                  );
                  return;
                }
                final dup = state.requirements.any(
                  (r) =>
                      r.courseId == courseId &&
                      r.sectionId == section.id &&
                      r.teacherId == teacherId,
                );
                if (dup) {
                  setState(() => error = 'Already assigned to this section.');
                  return;
                }
                await onSave(
                  CourseRequirement(
                    id: IdGenerator.nextId('req'),
                    courseId: courseId,
                    sectionId: section.id,
                    teacherId: teacherId,
                    weeklyLectures: weekly,
                    durationSlots: duration,
                  ),
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Assign'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final StudentSection section;
  final List<CourseRequirement> requirements;
  final Map<String, Course> courseMap;
  final Map<String, dynamic> teacherMap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onAssignCourse;
  final Future<void> Function(String id) onDeleteRequirement;

  const _SectionCard({
    required this.section,
    required this.requirements,
    required this.courseMap,
    required this.teacherMap,
    required this.onEdit,
    required this.onDelete,
    required this.onAssignCourse,
    required this.onDeleteRequirement,
  });

  @override
  Widget build(BuildContext context) {
    final totalLectures = requirements.fold<int>(
      0,
      (s, r) => s + r.weeklyLectures,
    );
    final totalSlots = requirements.fold<int>(
      0,
      (s, r) => s + r.totalWeeklySlots,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppTheme.skyTint,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(
                    Icons.groups,
                    color: AppTheme.royalBlue,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        section.code,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${section.name} • ${section.program} Sem ${section.semester}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Edit Section',
                  icon: const Icon(Icons.edit_outlined, size: 19),
                  onPressed: onEdit,
                ),
                IconButton(
                  tooltip: 'Delete Section',
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 19,
                    color: AppTheme.danger,
                  ),
                  onPressed: onDelete,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                StatusBadge(
                  label: '${section.studentCount} students',
                  tone: BadgeTone.primary,
                  icon: Icons.people_outline,
                ),
                StatusBadge(
                  label: '$totalLectures lectures ($totalSlots hrs/wk)',
                  tone: BadgeTone.info,
                  icon: Icons.schedule_outlined,
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 8),
            Row(
              children: [
                const Text(
                  'Assigned Courses',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: onAssignCourse,
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Assign'),
                ),
              ],
            ),
            if (requirements.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  'No courses assigned yet.',
                  style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
                ),
              )
            else
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final req in requirements)
                    InputChip(
                      label: Text(
                        '${courseMap[req.courseId]?.code ?? req.courseId} (${req.weeklyLectures}×${req.durationSlots}h)',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      tooltip:
                          '${courseMap[req.courseId]?.name ?? ''} • ${teacherMap[req.teacherId]?.name ?? ''}',
                      onDeleted: () => onDeleteRequirement(req.id),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
