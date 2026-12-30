import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/id_generator.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_badge.dart';
import '../../models/course.dart';
import '../../models/section.dart';
import '../../models/teacher.dart';
import '../../scheduling/presentation/providers/app_providers.dart';

class CoursesPage extends ConsumerWidget {
  const CoursesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appControllerProvider);
    final controller = ref.read(appControllerProvider.notifier);
    final teacherMap = {for (final t in state.teachers) t.id: t};
    final courseMap = {for (final c in state.courses) c.id: c};
    final sectionMap = {for (final s in state.sections) s.id: s};

    return DefaultTabController(
      length: 2,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(
              title: 'Course Management',
              subtitle: 'Define courses, laboratory flags, lecture durations, and weekly section assignments.',
              actions: [
                OutlinedButton.icon(
                  onPressed:
                      state.courses.isEmpty ||
                          state.sections.isEmpty ||
                          state.teachers.isEmpty
                      ? null
                      : () => _openRequirementDialog(
                          context,
                          courses: state.courses,
                          sections: state.sections,
                          teachers: state.teachers,
                          existing: state.requirements,
                          onSave: controller.saveRequirement,
                        ),
                  icon: const Icon(Icons.assignment_add, size: 18),
                  label: const Text('Assign Course'),
                ),
                FilledButton.icon(
                  onPressed: () => _openCourseDialog(
                    context,
                    teachers: state.teachers,
                    existing: state.courses,
                    onSave: controller.saveCourse,
                  ),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add Course'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: [
                Tab(text: 'Course Catalog'),
                Tab(text: 'Lecture Requirements & Assignments'),
              ],
            ),
            const SizedBox(height: 14),
            Expanded(
              child: TabBarView(
                children: [
                  // Tab 1: Courses catalog
                  state.courses.isEmpty
                      ? Card(
                          child: EmptyStateView(
                            icon: Icons.menu_book_outlined,
                            title: 'No courses defined',
                            message: 'Add theory or laboratory courses to begin assigning them to sections.',
                          ),
                        )
                      : Card(
                          clipBehavior: Clip.antiAlias,
                          child: SingleChildScrollView(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: DataTable(
                                columns: const [
                                  DataColumn(label: Text('Course')),
                                  DataColumn(label: Text('Type')),
                                  DataColumn(label: Text('Duration')),
                                  DataColumn(label: Text('Credits')),
                                  DataColumn(label: Text('Default Faculty')),
                                  DataColumn(label: Text('Actions')),
                                ],
                                rows: [
                                  for (final course in state.courses)
                                    DataRow(
                                      cells: [
                                        DataCell(
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Container(
                                                width: 10,
                                                height: 28,
                                                decoration: BoxDecoration(
                                                  color: Color(
                                                    course.colorValue,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              Column(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    course.code,
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                  Text(
                                                    course.name,
                                                    style: const TextStyle(
                                                      fontSize: 11.5,
                                                      color: AppTheme.textMuted,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                        DataCell(
                                          StatusBadge(
                                            label: course.isLab
                                                ? 'Laboratory'
                                                : 'Theory',
                                            tone: course.isLab
                                                ? BadgeTone.info
                                                : BadgeTone.primary,
                                          ),
                                        ),
                                        DataCell(
                                          Text(
                                            '${course.durationSlots} slot(s)',
                                          ),
                                        ),
                                        DataCell(
                                          Text('${course.creditHours} CH'),
                                        ),
                                        DataCell(
                                          Text(
                                            teacherMap[course.defaultTeacherId]
                                                    ?.name ??
                                                'Unassigned',
                                          ),
                                        ),
                                        DataCell(
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              IconButton(
                                                tooltip: 'Edit Course',
                                                icon: const Icon(
                                                  Icons.edit_outlined,
                                                  size: 19,
                                                ),
                                                onPressed: () =>
                                                    _openCourseDialog(
                                                      context,
                                                      course: course,
                                                      teachers: state.teachers,
                                                      existing: state.courses,
                                                      onSave:
                                                          controller.saveCourse,
                                                    ),
                                              ),
                                              IconButton(
                                                tooltip: 'Delete Course',
                                                icon: const Icon(
                                                  Icons.delete_outline,
                                                  size: 19,
                                                  color: AppTheme.danger,
                                                ),
                                                onPressed: () async {
                                                  final ok =
                                                      await showConfirmDialog(
                                                        context,
                                                        title: 'Delete Course?',
                                                        message:
                                                            'Deleting ${course.code} also deletes its section assignments and scheduled entries.',
                                                      );
                                                  if (ok) {
                                                    await controller
                                                        .deleteCourse(
                                                          course.id,
                                                        );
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
                          ),
                        ),

                  // Tab 2: Course Requirements (Course + Section + Teacher + weekly lectures)
                  state.requirements.isEmpty
                      ? Card(
                          child: EmptyStateView(
                            icon: Icons.assignment_outlined,
                            title: 'No lecture assignments yet',
                            message: 'Link courses to student sections and teachers with weekly lecture counts.',
                          ),
                        )
                      : Card(
                          clipBehavior: Clip.antiAlias,
                          child: SingleChildScrollView(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: DataTable(
                                columns: const [
                                  DataColumn(label: Text('Course')),
                                  DataColumn(label: Text('Section')),
                                  DataColumn(label: Text('Teacher')),
                                  DataColumn(label: Text('Weekly Lectures')),
                                  DataColumn(label: Text('Duration')),
                                  DataColumn(label: Text('Actions')),
                                ],
                                rows: [
                                  for (final req in state.requirements)
                                    DataRow(
                                      cells: [
                                        DataCell(
                                          Text(
                                            '${courseMap[req.courseId]?.code ?? req.courseId} — '
                                            '${courseMap[req.courseId]?.name ?? ''}',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        DataCell(
                                          StatusBadge(
                                            label:
                                                sectionMap[req.sectionId]
                                                    ?.code ??
                                                req.sectionId,
                                            tone: BadgeTone.primary,
                                          ),
                                        ),
                                        DataCell(
                                          Text(
                                            teacherMap[req.teacherId]?.name ??
                                                req.teacherId,
                                          ),
                                        ),
                                        DataCell(
                                          Text('${req.weeklyLectures} / wk'),
                                        ),
                                        DataCell(
                                          Text('${req.durationSlots} slot(s)'),
                                        ),
                                        DataCell(
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              IconButton(
                                                tooltip: 'Edit Assignment',
                                                icon: const Icon(
                                                  Icons.edit_outlined,
                                                  size: 19,
                                                ),
                                                onPressed: () =>
                                                    _openRequirementDialog(
                                                      context,
                                                      requirement: req,
                                                      courses: state.courses,
                                                      sections: state.sections,
                                                      teachers: state.teachers,
                                                      existing:
                                                          state.requirements,
                                                      onSave: controller
                                                          .saveRequirement,
                                                    ),
                                              ),
                                              IconButton(
                                                tooltip: 'Delete Assignment',
                                                icon: const Icon(
                                                  Icons.delete_outline,
                                                  size: 19,
                                                  color: AppTheme.danger,
                                                ),
                                                onPressed: () async {
                                                  final ok =
                                                      await showConfirmDialog(
                                                        context,
                                                        title: 'Remove Assignment?',
                                                        message: 'Remove this weekly lecture requirement?',
                                                      );
                                                  if (ok) {
                                                    await controller
                                                        .deleteRequirement(
                                                          req.id,
                                                        );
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

  Future<void> _openCourseDialog(
    BuildContext context, {
    Course? course,
    required List<Teacher> teachers,
    required List<Course> existing,
    required Future<void> Function(Course) onSave,
  }) async {
    final formKey = GlobalKey<FormState>();
    final codeCtrl = TextEditingController(text: course?.code ?? '');
    final nameCtrl = TextEditingController(text: course?.name ?? '');
    final creditCtrl = TextEditingController(
      text: (course?.creditHours ?? 3).toString(),
    );
    var durationSlots = course?.durationSlots ?? 1;
    var isLab = course?.isLab ?? false;
    var selectedTeacherId = course?.defaultTeacherId;
    var colorValue =
        course?.colorValue ??
        AppConstants.coursePaletteValues[existing.length %
            AppConstants.coursePaletteValues.length];

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(course == null ? 'Add Course' : 'Edit Course'),
          content: SizedBox(
            width: 460,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextFormField(
                            controller: codeCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Code *',
                              hintText: 'CS-301',
                            ),
                            validator: (v) {
                              final code = v?.trim() ?? '';
                              if (code.length < 2) return 'Required';
                              final dup = existing.any(
                                (c) =>
                                    c.id != course?.id &&
                                    c.code.toLowerCase() == code.toLowerCase(),
                              );
                              if (dup) return 'Duplicate code';
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 1,
                          child: TextFormField(
                            controller: creditCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Credits *',
                            ),
                            validator: (v) {
                              final n = int.tryParse(v?.trim() ?? '');
                              if (n == null || n < 1 || n > 6) return '1–6';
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
                        labelText: 'Course Title *',
                        hintText: 'e.g., Operating Systems',
                      ),
                      validator: (v) => (v == null || v.trim().length < 2)
                          ? 'Course title is required.'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String?>(
                      initialValue:
                          teachers.any((t) => t.id == selectedTeacherId)
                          ? selectedTeacherId
                          : null,
                      decoration: const InputDecoration(
                        labelText: 'Default Teacher',
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('None'),
                        ),
                        for (final t in teachers)
                          DropdownMenuItem<String?>(
                            value: t.id,
                            child: Text(t.name),
                          ),
                      ],
                      onChanged: (v) => setState(() => selectedTeacherId = v),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            initialValue: durationSlots,
                            decoration: const InputDecoration(
                              labelText: 'Lecture Duration',
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 1,
                                child: Text('1 Slot (1h)'),
                              ),
                              DropdownMenuItem(
                                value: 2,
                                child: Text('2 Slots (2h)'),
                              ),
                              DropdownMenuItem(
                                value: 3,
                                child: Text('3 Slots (3h)'),
                              ),
                            ],
                            onChanged: (v) =>
                                setState(() => durationSlots = v ?? 1),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                              'Lab Course',
                              style: TextStyle(fontSize: 13),
                            ),
                            value: isLab,
                            onChanged: (v) => setState(() {
                              isLab = v;
                              if (v && durationSlots == 1) durationSlots = 2;
                            }),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Course Color',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final cVal in AppConstants.coursePaletteValues)
                          InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => setState(() => colorValue = cVal),
                            child: Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                color: Color(cVal),
                                shape: BoxShape.circle,
                                border: colorValue == cVal
                                    ? Border.all(
                                        color: AppTheme.textPrimary,
                                        width: 2.5,
                                      )
                                    : null,
                              ),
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
                await onSave(
                  Course(
                    id: course?.id ?? IdGenerator.nextId('c'),
                    code: codeCtrl.text.trim().toUpperCase(),
                    name: nameCtrl.text.trim(),
                    defaultTeacherId: selectedTeacherId,
                    creditHours: int.parse(creditCtrl.text.trim()),
                    durationSlots: durationSlots,
                    isLab: isLab,
                    colorValue: colorValue,
                  ),
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Save Course'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openRequirementDialog(
    BuildContext context, {
    CourseRequirement? requirement,
    required List<Course> courses,
    required List<StudentSection> sections,
    required List<Teacher> teachers,
    required List<CourseRequirement> existing,
    required Future<void> Function(CourseRequirement) onSave,
  }) async {
    final formKey = GlobalKey<FormState>();
    var courseId = requirement?.courseId ?? courses.first.id;
    var sectionId = requirement?.sectionId ?? sections.first.id;
    var teacherId =
        requirement?.teacherId ??
        courses.first.defaultTeacherId ??
        teachers.first.id;
    final selectedCourse = courses.firstWhere((c) => c.id == courseId);
    var durationSlots =
        requirement?.durationSlots ?? selectedCourse.durationSlots;
    final weeklyCtrl = TextEditingController(
      text: (requirement?.weeklyLectures ?? (selectedCourse.isLab ? 1 : 3))
          .toString(),
    );
    String? duplicateError;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(
            requirement == null
                ? 'Assign Course to Section'
                : 'Edit Lecture Requirement',
          ),
          content: SizedBox(
            width: 460,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: courseId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Course *'),
                    items: [
                      for (final c in courses)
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
                      final c = courses.firstWhere((x) => x.id == v);
                      setState(() {
                        courseId = v;
                        durationSlots = c.durationSlots;
                        if (c.defaultTeacherId != null &&
                            teachers.any((t) => t.id == c.defaultTeacherId)) {
                          teacherId = c.defaultTeacherId!;
                        }
                        duplicateError = null;
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: sectionId,
                    decoration: const InputDecoration(labelText: 'Section *'),
                    items: [
                      for (final s in sections)
                        DropdownMenuItem(
                          value: s.id,
                          child: Text('${s.code} (${s.studentCount} students)'),
                        ),
                    ],
                    onChanged: (v) => setState(() {
                      sectionId = v ?? sectionId;
                      duplicateError = null;
                    }),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: teacherId,
                    decoration: const InputDecoration(labelText: 'Teacher *'),
                    items: [
                      for (final t in teachers)
                        DropdownMenuItem(value: t.id, child: Text(t.name)),
                    ],
                    onChanged: (v) => setState(() {
                      teacherId = v ?? teacherId;
                      duplicateError = null;
                    }),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: weeklyCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Weekly Lectures *',
                          ),
                          validator: (v) {
                            final n = int.tryParse(v?.trim() ?? '');
                            if (n == null || n < 1 || n > 10) return '1–10';
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: durationSlots,
                          decoration: const InputDecoration(
                            labelText: 'Duration',
                          ),
                          items: const [
                            DropdownMenuItem(value: 1, child: Text('1 Slot')),
                            DropdownMenuItem(value: 2, child: Text('2 Slots')),
                            DropdownMenuItem(value: 3, child: Text('3 Slots')),
                          ],
                          onChanged: (v) =>
                              setState(() => durationSlots = v ?? 1),
                        ),
                      ),
                    ],
                  ),
                  if (duplicateError != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      duplicateError!,
                      style: const TextStyle(
                        color: AppTheme.danger,
                        fontSize: 12,
                      ),
                    ),
                  ],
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
                final dup = existing.any(
                  (r) =>
                      r.id != requirement?.id &&
                      r.courseId == courseId &&
                      r.sectionId == sectionId &&
                      r.teacherId == teacherId,
                );
                if (dup) {
                  setState(() {
                    duplicateError = 'This exact course, section, and teacher assignment already exists.';
                  });
                  return;
                }
                await onSave(
                  CourseRequirement(
                    id: requirement?.id ?? IdGenerator.nextId('req'),
                    courseId: courseId,
                    sectionId: sectionId,
                    teacherId: teacherId,
                    weeklyLectures: int.parse(weeklyCtrl.text.trim()),
                    durationSlots: durationSlots,
                  ),
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Save Assignment'),
            ),
          ],
        ),
      ),
    );
  }
}
