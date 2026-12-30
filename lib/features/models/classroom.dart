import 'dart:convert';

enum ClassroomType {
  lecture,
  lab;

  String get label => this == ClassroomType.lab ? 'Laboratory' : 'Classroom';

  static ClassroomType fromString(String value) {
    final normalized = value.toLowerCase().trim();
    if (normalized == 'lab' || normalized == 'laboratory') {
      return ClassroomType.lab;
    }
    return ClassroomType.lecture;
  }
}

class Classroom {
  final String id;
  final String code;
  final String name;
  final String building;
  final int capacity;
  final ClassroomType type;

  /// Keys encoded as `"Day|slotIndex"` where the room is NOT available.
  final Set<String> unavailableSlots;

  const Classroom({
    required this.id,
    required this.code,
    required this.name,
    this.building = 'Academic Block',
    required this.capacity,
    required this.type,
    this.unavailableSlots = const {},
  });

  bool get isLab => type == ClassroomType.lab;

  static String slotKey(String day, int slotIndex) => '$day|$slotIndex';

  bool isAvailableAt(String day, int slotIndex) =>
      !unavailableSlots.contains(slotKey(day, slotIndex));

  Classroom copyWith({
    String? id,
    String? code,
    String? name,
    String? building,
    int? capacity,
    ClassroomType? type,
    Set<String>? unavailableSlots,
  }) {
    return Classroom(
      id: id ?? this.id,
      code: code ?? this.code,
      name: name ?? this.name,
      building: building ?? this.building,
      capacity: capacity ?? this.capacity,
      type: type ?? this.type,
      unavailableSlots: unavailableSlots ?? this.unavailableSlots,
    );
  }

  Map<String, Object?> toMap() => {
    'id': id,
    'code': code,
    'name': name,
    'building': building,
    'capacity': capacity,
    'type': type.name,
    'unavailable_slots': jsonEncode(unavailableSlots.toList()..sort()),
  };

  factory Classroom.fromMap(Map<String, Object?> map) {
    final raw = map['unavailable_slots'] as String?;
    final parsed = <String>{};
    if (raw != null && raw.isNotEmpty) {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        for (final item in decoded) {
          if (item is String) parsed.add(item);
        }
      }
    }
    return Classroom(
      id: map['id'] as String,
      code: map['code'] as String,
      name: map['name'] as String,
      building: (map['building'] as String?) ?? 'Academic Block',
      capacity: (map['capacity'] as num).toInt(),
      type: ClassroomType.fromString((map['type'] as String?) ?? 'lecture'),
      unavailableSlots: parsed,
    );
  }
}
