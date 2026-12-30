class StudentSection {
  final String id;
  final String code;
  final String name;
  final String program;
  final int semester;
  final int studentCount;

  const StudentSection({
    required this.id,
    required this.code,
    required this.name,
    required this.program,
    required this.semester,
    required this.studentCount,
  });

  StudentSection copyWith({
    String? id,
    String? code,
    String? name,
    String? program,
    int? semester,
    int? studentCount,
  }) {
    return StudentSection(
      id: id ?? this.id,
      code: code ?? this.code,
      name: name ?? this.name,
      program: program ?? this.program,
      semester: semester ?? this.semester,
      studentCount: studentCount ?? this.studentCount,
    );
  }

  Map<String, Object?> toMap() => {
    'id': id,
    'code': code,
    'name': name,
    'program': program,
    'semester': semester,
    'student_count': studentCount,
  };

  factory StudentSection.fromMap(Map<String, Object?> map) {
    return StudentSection(
      id: map['id'] as String,
      code: map['code'] as String,
      name: map['name'] as String,
      program: (map['program'] as String?) ?? 'BSCS',
      semester: (map['semester'] as num?)?.toInt() ?? 1,
      studentCount: (map['student_count'] as num).toInt(),
    );
  }
}
