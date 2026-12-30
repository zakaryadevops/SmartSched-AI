import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../features/models/classroom.dart';
import '../../features/models/course.dart';
import '../../features/models/schedule_config.dart';
import '../../features/models/section.dart';
import '../../features/models/teacher.dart';
import '../../features/models/timetable_entry.dart';
import '../utils/time_utils.dart';

class TimetableGrid extends StatelessWidget {
  final ScheduleConfig config;
  final List<TimetableEntry> entries;
  final Map<String, Course> courses;
  final Map<String, Teacher> teachers;
  final Map<String, StudentSection> sections;
  final Map<String, Classroom> classrooms;
  final bool showSectionBadge;
  final bool showTeacherName;
  final bool showRoomCode;

  const TimetableGrid({
    super.key,
    required this.config,
    required this.entries,
    required this.courses,
    required this.teachers,
    required this.sections,
    required this.classrooms,
    this.showSectionBadge = true,
    this.showTeacherName = true,
    this.showRoomCode = true,
  });

  @override
  Widget build(BuildContext context) {
    final days = config.workingDays;
    final slots = List<TimeSlotConfig>.from(config.timeSlots)
      ..sort((a, b) => a.slotIndex.compareTo(b.slotIndex));

    if (days.isEmpty || slots.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Text(
          'No working days or time slots configured.',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
      );
    }

    const timeColWidth = 108.0;
    const dayColWidth = 180.0;
    final totalWidth = timeColWidth + days.length * dayColWidth;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: totalWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header row
              Container(
                color: AppTheme.navy,
                child: Row(
                  children: [
                    const SizedBox(
                      width: timeColWidth,
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        child: Text(
                          'TIME SLOT',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.7,
                          ),
                        ),
                      ),
                    ),
                    for (final day in days)
                      SizedBox(
                        width: dayColWidth,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                          decoration: const BoxDecoration(
                            border: Border(
                              left: BorderSide(color: Colors.white12),
                            ),
                          ),
                          child: Text(
                            day,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // Time rows
              for (final slot in slots)
                if (slot.isBreak)
                  Container(
                    height: 36,
                    decoration: const BoxDecoration(
                      color: Color(0xFFF1F5F9),
                      border: Border(
                        top: BorderSide(color: AppTheme.borderSubtle),
                      ),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: timeColWidth,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Text(
                              slot.label,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textMuted,
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Center(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.free_breakfast_outlined,
                                  size: 14,
                                  color: AppTheme.textMuted,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  slot.displayLabel.toUpperCase(),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.0,
                                    color: AppTheme.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Container(
                    constraints: const BoxConstraints(minHeight: 88),
                    decoration: const BoxDecoration(
                      border: Border(
                        top: BorderSide(color: AppTheme.borderSubtle),
                      ),
                    ),
                    child: IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            width: timeColWidth,
                            child: Container(
                              color: const Color(0xFFF8FAFC),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 10,
                              ),
                              alignment: Alignment.centerLeft,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    slot.startTime,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    slot.endTime,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppTheme.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          for (final day in days)
                            SizedBox(
                              width: dayColWidth,
                              child: Container(
                                decoration: const BoxDecoration(
                                  border: Border(
                                    left: BorderSide(
                                      color: AppTheme.borderSubtle,
                                    ),
                                  ),
                                ),
                                padding: const EdgeInsets.all(6),
                                child: _buildCell(day, slot.slotIndex),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCell(String day, int slotIndex) {
    final cellEntries =
        entries.where((e) => e.occupiesSlot(day, slotIndex)).toList()
          ..sort((a, b) => a.courseId.compareTo(b.courseId));

    if (cellEntries.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < cellEntries.length; i++) ...[
          if (i > 0) const SizedBox(height: 5),
          _EntryChip(
            entry: cellEntries[i],
            isContinuation: cellEntries[i].startSlotIndex != slotIndex,
            course: courses[cellEntries[i].courseId],
            teacher: teachers[cellEntries[i].teacherId],
            section: sections[cellEntries[i].sectionId],
            room: classrooms[cellEntries[i].classroomId],
            showSectionBadge: showSectionBadge,
            showTeacherName: showTeacherName,
            showRoomCode: showRoomCode,
          ),
        ],
      ],
    );
  }
}

class _EntryChip extends StatelessWidget {
  final TimetableEntry entry;
  final bool isContinuation;
  final Course? course;
  final Teacher? teacher;
  final StudentSection? section;
  final Classroom? room;
  final bool showSectionBadge;
  final bool showTeacherName;
  final bool showRoomCode;

  const _EntryChip({
    required this.entry,
    required this.isContinuation,
    required this.course,
    required this.teacher,
    required this.section,
    required this.room,
    required this.showSectionBadge,
    required this.showTeacherName,
    required this.showRoomCode,
  });

  @override
  Widget build(BuildContext context) {
    final baseColor = Color(course?.colorValue ?? 0xFF1E40AF);
    final bgColor = baseColor.withValues(alpha: isContinuation ? 0.08 : 0.12);
    final borderColor = baseColor.withValues(
      alpha: isContinuation ? 0.25 : 0.45,
    );
    final isLab = entry.isLab || (course?.isLab ?? false);

    return Tooltip(
      message: [
        '${course?.code ?? entry.courseId} - ${course?.name ?? ''}',
        if (section != null)
          'Section: ${section!.code} (${section!.studentCount})',
        if (teacher != null) 'Teacher: ${teacher!.name}',
        if (room != null)
          'Room: ${room!.code} (${room!.type.label}, cap ${room!.capacity})',
        '${TimeUtils.shortDay(entry.day)} • ${entry.durationSlots}h • Lecture #${entry.lectureNumber}',
      ].join('\n'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(8),
          border: Border(
            left: BorderSide(color: baseColor, width: 3.5),
            top: BorderSide(color: borderColor, width: 0.7),
            right: BorderSide(color: borderColor, width: 0.7),
            bottom: BorderSide(color: borderColor, width: 0.7),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    isContinuation
                        ? '${course?.code ?? ''} (cont.)'
                        : (course?.code ?? entry.courseId),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: baseColor,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (isLab)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: baseColor,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text(
                      'LAB',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
              ],
            ),
            if (!isContinuation) ...[
              const SizedBox(height: 2),
              Text(
                course?.name ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (showTeacherName && teacher != null) ...[
                const SizedBox(height: 2),
                Text(
                  teacher!.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 10.5,
                  ),
                ),
              ],
              const SizedBox(height: 3),
              Wrap(
                spacing: 4,
                runSpacing: 2,
                children: [
                  if (showRoomCode && room != null)
                    _TinyMetaPill(
                      icon: Icons.meeting_room_outlined,
                      text: room!.code,
                      color: AppTheme.textSecondary,
                    ),
                  if (showSectionBadge && section != null)
                    _TinyMetaPill(
                      icon: Icons.groups_outlined,
                      text: section!.code,
                      color: baseColor,
                    ),
                ],
              ),
            ] else ...[
              const SizedBox(height: 2),
              Text(
                '${room?.code ?? ''} • ${section?.code ?? ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 10,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TinyMetaPill extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;

  const _TinyMetaPill({
    required this.icon,
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 10.5, color: color),
        const SizedBox(width: 2),
        Text(
          text,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }
}
