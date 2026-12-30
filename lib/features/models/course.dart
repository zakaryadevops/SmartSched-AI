class Course {
  final String id;
  final String code;
  final String name;
  final String? defaultTeacherId;
  final int creditHours;
  final int durationSlots;
  final bool isLab;
  final int colorValue;

  const Course({
    required this.id,
    required this.code,
    required this.name,
    this.defaultTeacherId,
    required this.creditHours,
    this.durationSlots = 1,
    this.isLab = false,
    this.colorValue = 0xFF1E40AF,
  });

  Course copyWith({
    String? id,
    String? code,
    String? name,
    String? defaultTeacherId,
    bool clearDefaultTeacher = false,
    int? creditHours,
    int? durationSlots,
    bool? isLab,
    int? colorValue,
  }) {
    return Course(
      id: id ?? this.id,
      code: code ?? this.code,
      name: name ?? this.name,
      defaultTeacherId: clearDefaultTeacher
          ? null
          : (defaultTeacherId ?? this.defaultTeacherId),
      creditHours: creditHours ?? this.creditHours,
      durationSlots: durationSlots ?? this.durationSlots,
      isLab: isLab ?? this.isLab,
      colorValue: colorValue ?? this.colorValue,
    );
  }

  Map<String, Object?> toMap() => {
    'id': id,
    'code': code,
    'name': name,
    'default_teacher_id': defaultTeacherId,
    'credit_hours': creditHours,
    'duration_slots': durationSlots,
    'is_lab': isLab ? 1 : 0,
    'color_value': colorValue,
  };

  factory Course.fromMap(Map<String, Object?> map) {
    return Course(
      id: map['id'] as String,
      code: map['code'] as String,
      name: map['name'] as String,
      defaultTeacherId: map['default_teacher_id'] as String?,
      creditHours: (map['credit_hours'] as num).toInt(),
      durationSlots: (map['duration_slots'] as num?)?.toInt() ?? 1,
      isLab: ((map['is_lab'] as num?)?.toInt() ?? 0) == 1,
      colorValue: (map['color_value'] as num?)?.toInt() ?? 0xFF1E40AF,
    );
  }
}

class CourseRequirement {
  final String id;
  final String courseId;
  final String sectionId;
  final String teacherId;
  final int weeklyLectures;
  final int durationSlots;

  const CourseRequirement({
    required this.id,
    required this.courseId,
    required this.sectionId,
    required this.teacherId,
    required this.weeklyLectures,
    this.durationSlots = 1,
  });

  int get totalWeeklySlots => weeklyLectures * durationSlots;

  CourseRequirement copyWith({
    String? id,
    String? courseId,
    String? sectionId,
    String? teacherId,
    int? weeklyLectures,
    int? durationSlots,
  }) {
    return CourseRequirement(
      id: id ?? this.id,
      courseId: courseId ?? this.courseId,
      sectionId: sectionId ?? this.sectionId,
      teacherId: teacherId ?? this.teacherId,
      weeklyLectures: weeklyLectures ?? this.weeklyLectures,
      durationSlots: durationSlots ?? this.durationSlots,
    );
  }

  Map<String, Object?> toMap() => {
    'id': id,
    'course_id': courseId,
    'section_id': sectionId,
    'teacher_id': teacherId,
    'weekly_lectures': weeklyLectures,
    'duration_slots': durationSlots,
  };

  factory CourseRequirement.fromMap(Map<String, Object?> map) {
    return CourseRequirement(
      id: map['id'] as String,
      courseId: map['course_id'] as String,
      sectionId: map['section_id'] as String,
      teacherId: map['teacher_id'] as String,
      weeklyLectures: (map['weekly_lectures'] as num).toInt(),
      durationSlots: (map['duration_slots'] as num?)?.toInt() ?? 1,
    );
  }
}
