class TeacherAvailability {
  final String id;
  final String teacherId;
  final String day;
  final int slotIndex;
  final bool isAvailable;

  const TeacherAvailability({
    required this.id,
    required this.teacherId,
    required this.day,
    required this.slotIndex,
    required this.isAvailable,
  });

  TeacherAvailability copyWith({
    String? id,
    String? teacherId,
    String? day,
    int? slotIndex,
    bool? isAvailable,
  }) {
    return TeacherAvailability(
      id: id ?? this.id,
      teacherId: teacherId ?? this.teacherId,
      day: day ?? this.day,
      slotIndex: slotIndex ?? this.slotIndex,
      isAvailable: isAvailable ?? this.isAvailable,
    );
  }

  Map<String, Object?> toMap() => {
    'id': id,
    'teacher_id': teacherId,
    'day': day,
    'slot_index': slotIndex,
    'is_available': isAvailable ? 1 : 0,
  };

  factory TeacherAvailability.fromMap(Map<String, Object?> map) {
    return TeacherAvailability(
      id: map['id'] as String,
      teacherId: map['teacher_id'] as String,
      day: map['day'] as String,
      slotIndex: (map['slot_index'] as num).toInt(),
      isAvailable: ((map['is_available'] as num?)?.toInt() ?? 1) == 1,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TeacherAvailability &&
          id == other.id &&
          teacherId == other.teacherId &&
          day == other.day &&
          slotIndex == other.slotIndex &&
          isAvailable == other.isAvailable;

  @override
  int get hashCode => Object.hash(id, teacherId, day, slotIndex, isAvailable);
}

class Teacher {
  final String id;
  final String name;
  final String department;
  final String email;
  final int maxDailyHours;
  final int maxWeeklyHours;
  final List<TeacherAvailability> availability;

  const Teacher({
    required this.id,
    required this.name,
    required this.department,
    required this.email,
    required this.maxDailyHours,
    required this.maxWeeklyHours,
    this.availability = const [],
  });

  /// Returns true unless explicitly marked unavailable in [availability].
  bool isAvailableAt(String day, int slotIndex) {
    for (final slot in availability) {
      if (slot.day == day && slot.slotIndex == slotIndex) {
        return slot.isAvailable;
      }
    }
    return true;
  }

  int get unavailableSlotCount =>
      availability.where((element) => !element.isAvailable).length;

  Teacher copyWith({
    String? id,
    String? name,
    String? department,
    String? email,
    int? maxDailyHours,
    int? maxWeeklyHours,
    List<TeacherAvailability>? availability,
  }) {
    return Teacher(
      id: id ?? this.id,
      name: name ?? this.name,
      department: department ?? this.department,
      email: email ?? this.email,
      maxDailyHours: maxDailyHours ?? this.maxDailyHours,
      maxWeeklyHours: maxWeeklyHours ?? this.maxWeeklyHours,
      availability: availability ?? this.availability,
    );
  }

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'department': department,
    'email': email,
    'max_daily_hours': maxDailyHours,
    'max_weekly_hours': maxWeeklyHours,
  };

  factory Teacher.fromMap(
    Map<String, Object?> map, {
    List<TeacherAvailability> availability = const [],
  }) {
    return Teacher(
      id: map['id'] as String,
      name: map['name'] as String,
      department: (map['department'] as String?) ?? 'Computer Science',
      email: (map['email'] as String?) ?? '',
      maxDailyHours: (map['max_daily_hours'] as num).toInt(),
      maxWeeklyHours: (map['max_weekly_hours'] as num).toInt(),
      availability: availability,
    );
  }

  @override
  String toString() => 'Teacher($id, $name)';
}
