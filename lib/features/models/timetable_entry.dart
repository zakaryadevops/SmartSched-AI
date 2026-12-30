class TimetableEntry {
  final String id;
  final String generationId;
  final String courseId;
  final String teacherId;
  final String sectionId;
  final String classroomId;
  final String day;
  final int startSlotIndex;
  final int durationSlots;
  final int lectureNumber;
  final bool isLab;

  const TimetableEntry({
    required this.id,
    required this.generationId,
    required this.courseId,
    required this.teacherId,
    required this.sectionId,
    required this.classroomId,
    required this.day,
    required this.startSlotIndex,
    this.durationSlots = 1,
    this.lectureNumber = 1,
    this.isLab = false,
  });

  int get endSlotIndexExclusive => startSlotIndex + durationSlots;

  bool occupiesSlot(String targetDay, int targetSlotIndex) =>
      day == targetDay &&
      targetSlotIndex >= startSlotIndex &&
      targetSlotIndex < endSlotIndexExclusive;

  bool overlapsWith(TimetableEntry other) =>
      day == other.day &&
      startSlotIndex < other.endSlotIndexExclusive &&
      other.startSlotIndex < endSlotIndexExclusive;

  TimetableEntry copyWith({
    String? id,
    String? generationId,
    String? courseId,
    String? teacherId,
    String? sectionId,
    String? classroomId,
    String? day,
    int? startSlotIndex,
    int? durationSlots,
    int? lectureNumber,
    bool? isLab,
  }) {
    return TimetableEntry(
      id: id ?? this.id,
      generationId: generationId ?? this.generationId,
      courseId: courseId ?? this.courseId,
      teacherId: teacherId ?? this.teacherId,
      sectionId: sectionId ?? this.sectionId,
      classroomId: classroomId ?? this.classroomId,
      day: day ?? this.day,
      startSlotIndex: startSlotIndex ?? this.startSlotIndex,
      durationSlots: durationSlots ?? this.durationSlots,
      lectureNumber: lectureNumber ?? this.lectureNumber,
      isLab: isLab ?? this.isLab,
    );
  }

  Map<String, Object?> toMap() => {
    'id': id,
    'generation_id': generationId,
    'course_id': courseId,
    'teacher_id': teacherId,
    'section_id': sectionId,
    'classroom_id': classroomId,
    'day': day,
    'start_slot_index': startSlotIndex,
    'duration_slots': durationSlots,
    'lecture_number': lectureNumber,
    'is_lab': isLab ? 1 : 0,
  };

  factory TimetableEntry.fromMap(Map<String, Object?> map) {
    return TimetableEntry(
      id: map['id'] as String,
      generationId: map['generation_id'] as String,
      courseId: map['course_id'] as String,
      teacherId: map['teacher_id'] as String,
      sectionId: map['section_id'] as String,
      classroomId: map['classroom_id'] as String,
      day: map['day'] as String,
      startSlotIndex: (map['start_slot_index'] as num).toInt(),
      durationSlots: (map['duration_slots'] as num?)?.toInt() ?? 1,
      lectureNumber: (map['lecture_number'] as num?)?.toInt() ?? 1,
      isLab: ((map['is_lab'] as num?)?.toInt() ?? 0) == 1,
    );
  }

  Map<String, Object?> toJson() => toMap();

  factory TimetableEntry.fromJson(Map<String, Object?> json) =>
      TimetableEntry.fromMap(json);
}
