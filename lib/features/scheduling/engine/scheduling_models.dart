import '../../models/classroom.dart';
import '../../models/course.dart';
import '../../models/schedule_config.dart';
import '../../models/section.dart';
import '../../models/teacher.dart';

class SchedulingInput {
  final List<Teacher> teachers;
  final List<Course> courses;
  final List<StudentSection> sections;
  final List<Classroom> classrooms;
  final List<CourseRequirement> requirements;
  final ScheduleConfig config;

  const SchedulingInput({
    required this.teachers,
    required this.courses,
    required this.sections,
    required this.classrooms,
    required this.requirements,
    required this.config,
  });

  Map<String, Teacher> get teacherMap => {for (final t in teachers) t.id: t};
  Map<String, Course> get courseMap => {for (final c in courses) c.id: c};
  Map<String, StudentSection> get sectionMap => {
    for (final s in sections) s.id: s,
  };
  Map<String, Classroom> get classroomMap => {
    for (final r in classrooms) r.id: r,
  };

  int get totalRequiredLectures =>
      requirements.fold<int>(0, (sum, r) => sum + r.weeklyLectures);
}

class LectureTask {
  final String taskId;
  final String requirementId;
  final String courseId;
  final String courseCode;
  final String courseName;
  final String teacherId;
  final String teacherName;
  final String sectionId;
  final String sectionCode;
  final int studentCount;
  final int lectureNumber;
  final int durationSlots;
  final bool isLab;

  const LectureTask({
    required this.taskId,
    required this.requirementId,
    required this.courseId,
    required this.courseCode,
    required this.courseName,
    required this.teacherId,
    required this.teacherName,
    required this.sectionId,
    required this.sectionCode,
    required this.studentCount,
    required this.lectureNumber,
    required this.durationSlots,
    required this.isLab,
  });

  static List<LectureTask> expandFromInput(SchedulingInput input) {
    final courses = input.courseMap;
    final teachers = input.teacherMap;
    final sections = input.sectionMap;
    final tasks = <LectureTask>[];

    for (final req in input.requirements) {
      final course = courses[req.courseId];
      final teacher = teachers[req.teacherId];
      final section = sections[req.sectionId];
      if (course == null || teacher == null || section == null) continue;
      if (req.weeklyLectures <= 0) continue;

      final duration = req.durationSlots > 0
          ? req.durationSlots
          : course.durationSlots;

      for (var i = 1; i <= req.weeklyLectures; i++) {
        tasks.add(
          LectureTask(
            taskId: '${req.id}_L$i',
            requirementId: req.id,
            courseId: course.id,
            courseCode: course.code,
            courseName: course.name,
            teacherId: teacher.id,
            teacherName: teacher.name,
            sectionId: section.id,
            sectionCode: section.code,
            studentCount: section.studentCount,
            lectureNumber: i,
            durationSlots: duration.clamp(1, 4),
            isLab: course.isLab,
          ),
        );
      }
    }

    // Canonical deterministic ordering before MRV breaks ties.
    tasks.sort((a, b) {
      final c = a.courseCode.compareTo(b.courseCode);
      if (c != 0) return c;
      final s = a.sectionCode.compareTo(b.sectionCode);
      if (s != 0) return s;
      return a.lectureNumber.compareTo(b.lectureNumber);
    });
    return tasks;
  }
}

class AssignmentCandidate {
  final String day;
  final int startSlotIndex;
  final String classroomId;
  final int dayOrder;

  const AssignmentCandidate({
    required this.day,
    required this.startSlotIndex,
    required this.classroomId,
    required this.dayOrder,
  });

  bool overlapsWithSlotRange(
    String otherDay,
    int otherStart,
    int otherDur,
    int selfDuration,
  ) {
    if (day != otherDay) return false;
    final endA = startSlotIndex + selfDuration;
    final endB = otherStart + otherDur;
    return startSlotIndex < endB && otherStart < endA;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AssignmentCandidate &&
          day == other.day &&
          startSlotIndex == other.startSlotIndex &&
          classroomId == other.classroomId;

  @override
  int get hashCode => Object.hash(day, startSlotIndex, classroomId);
}
