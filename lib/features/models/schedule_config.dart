import 'dart:convert';

class TimeSlotConfig {
  final int slotIndex;
  final String startTime;
  final String endTime;
  final bool isBreak;
  final String? breakLabel;

  const TimeSlotConfig({
    required this.slotIndex,
    required this.startTime,
    required this.endTime,
    this.isBreak = false,
    this.breakLabel,
  });

  String get label => '$startTime - $endTime';

  String get displayLabel => isBreak ? (breakLabel ?? 'Break') : label;

  TimeSlotConfig copyWith({
    int? slotIndex,
    String? startTime,
    String? endTime,
    bool? isBreak,
    String? breakLabel,
  }) {
    return TimeSlotConfig(
      slotIndex: slotIndex ?? this.slotIndex,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      isBreak: isBreak ?? this.isBreak,
      breakLabel: breakLabel ?? this.breakLabel,
    );
  }

  Map<String, Object?> toJson() => {
    'slotIndex': slotIndex,
    'startTime': startTime,
    'endTime': endTime,
    'isBreak': isBreak,
    'breakLabel': breakLabel,
  };

  factory TimeSlotConfig.fromJson(Map<String, Object?> json) {
    return TimeSlotConfig(
      slotIndex: (json['slotIndex'] as num).toInt(),
      startTime: json['startTime'] as String,
      endTime: json['endTime'] as String,
      isBreak: (json['isBreak'] as bool?) ?? false,
      breakLabel: json['breakLabel'] as String?,
    );
  }
}

class PenaltyWeights {
  final double teacherGap;
  final double excessiveConsecutive;
  final double unevenWorkload;
  final double roomChange;

  const PenaltyWeights({
    this.teacherGap = 5.0,
    this.excessiveConsecutive = 4.0,
    this.unevenWorkload = 3.0,
    this.roomChange = 2.0,
  });

  static const PenaltyWeights defaults = PenaltyWeights();

  static const double minTeacherGap = 2.0;
  static const double maxTeacherGap = 12.0;
  static const double minExcessiveConsecutive = 1.5;
  static const double maxExcessiveConsecutive = 10.0;
  static const double minUnevenWorkload = 1.0;
  static const double maxUnevenWorkload = 9.0;
  static const double minRoomChange = 0.5;
  static const double maxRoomChange = 7.0;

  PenaltyWeights clamped() => PenaltyWeights(
    teacherGap: teacherGap.clamp(minTeacherGap, maxTeacherGap).toDouble(),
    excessiveConsecutive: excessiveConsecutive
        .clamp(minExcessiveConsecutive, maxExcessiveConsecutive)
        .toDouble(),
    unevenWorkload: unevenWorkload
        .clamp(minUnevenWorkload, maxUnevenWorkload)
        .toDouble(),
    roomChange: roomChange.clamp(minRoomChange, maxRoomChange).toDouble(),
  );

  PenaltyWeights copyWith({
    double? teacherGap,
    double? excessiveConsecutive,
    double? unevenWorkload,
    double? roomChange,
  }) {
    return PenaltyWeights(
      teacherGap: teacherGap ?? this.teacherGap,
      excessiveConsecutive: excessiveConsecutive ?? this.excessiveConsecutive,
      unevenWorkload: unevenWorkload ?? this.unevenWorkload,
      roomChange: roomChange ?? this.roomChange,
    );
  }

  Map<String, Object?> toJson() => {
    'teacherGap': teacherGap,
    'excessiveConsecutive': excessiveConsecutive,
    'unevenWorkload': unevenWorkload,
    'roomChange': roomChange,
  };

  factory PenaltyWeights.fromJson(Map<String, Object?> json) {
    return PenaltyWeights(
      teacherGap: (json['teacherGap'] as num?)?.toDouble() ?? 5.0,
      excessiveConsecutive:
          (json['excessiveConsecutive'] as num?)?.toDouble() ?? 4.0,
      unevenWorkload: (json['unevenWorkload'] as num?)?.toDouble() ?? 3.0,
      roomChange: (json['roomChange'] as num?)?.toDouble() ?? 2.0,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PenaltyWeights &&
          (teacherGap - other.teacherGap).abs() < 1e-6 &&
          (excessiveConsecutive - other.excessiveConsecutive).abs() < 1e-6 &&
          (unevenWorkload - other.unevenWorkload).abs() < 1e-6 &&
          (roomChange - other.roomChange).abs() < 1e-6;

  @override
  int get hashCode =>
      Object.hash(teacherGap, excessiveConsecutive, unevenWorkload, roomChange);
}

class ScheduleConfig {
  final List<String> workingDays;
  final List<TimeSlotConfig> timeSlots;
  final int maxConsecutiveLectures;
  final int maxBacktrackIterations;
  final int maxOptimizationIterations;
  final int timeLimitMs;
  final bool enableForwardChecking;
  final bool enableOptimization;
  final bool enableAdaptiveAI;
  final PenaltyWeights penaltyWeights;

  const ScheduleConfig({
    required this.workingDays,
    required this.timeSlots,
    this.maxConsecutiveLectures = 3,
    this.maxBacktrackIterations = 50000,
    this.maxOptimizationIterations = 600,
    this.timeLimitMs = 8000,
    this.enableForwardChecking = true,
    this.enableOptimization = true,
    this.enableAdaptiveAI = true,
    this.penaltyWeights = PenaltyWeights.defaults,
  });

  List<TimeSlotConfig> get teachableSlots =>
      timeSlots.where((s) => !s.isBreak).toList()
        ..sort((a, b) => a.slotIndex.compareTo(b.slotIndex));

  TimeSlotConfig? slotByIndex(int index) {
    for (final slot in timeSlots) {
      if (slot.slotIndex == index) return slot;
    }
    return null;
  }

  bool isBreakSlot(int index) => slotByIndex(index)?.isBreak ?? false;

  int get totalTeachableSlotsPerWeek =>
      workingDays.length * teachableSlots.length;

  static ScheduleConfig defaults() {
    return const ScheduleConfig(
      workingDays: ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday'],
      timeSlots: [
        TimeSlotConfig(slotIndex: 0, startTime: '08:30', endTime: '09:30'),
        TimeSlotConfig(slotIndex: 1, startTime: '09:30', endTime: '10:30'),
        TimeSlotConfig(slotIndex: 2, startTime: '10:30', endTime: '11:30'),
        TimeSlotConfig(
          slotIndex: 3,
          startTime: '11:30',
          endTime: '12:00',
          isBreak: true,
          breakLabel: 'Midday Break',
        ),
        TimeSlotConfig(slotIndex: 4, startTime: '12:00', endTime: '13:00'),
        TimeSlotConfig(slotIndex: 5, startTime: '13:00', endTime: '14:00'),
        TimeSlotConfig(slotIndex: 6, startTime: '14:00', endTime: '15:00'),
        TimeSlotConfig(slotIndex: 7, startTime: '15:00', endTime: '16:00'),
      ],
      maxConsecutiveLectures: 3,
      maxBacktrackIterations: 50000,
      maxOptimizationIterations: 600,
      timeLimitMs: 8000,
      enableForwardChecking: true,
      enableOptimization: true,
      enableAdaptiveAI: true,
      penaltyWeights: PenaltyWeights.defaults,
    );
  }

  ScheduleConfig copyWith({
    List<String>? workingDays,
    List<TimeSlotConfig>? timeSlots,
    int? maxConsecutiveLectures,
    int? maxBacktrackIterations,
    int? maxOptimizationIterations,
    int? timeLimitMs,
    bool? enableForwardChecking,
    bool? enableOptimization,
    bool? enableAdaptiveAI,
    PenaltyWeights? penaltyWeights,
  }) {
    return ScheduleConfig(
      workingDays: workingDays ?? this.workingDays,
      timeSlots: timeSlots ?? this.timeSlots,
      maxConsecutiveLectures:
          maxConsecutiveLectures ?? this.maxConsecutiveLectures,
      maxBacktrackIterations:
          maxBacktrackIterations ?? this.maxBacktrackIterations,
      maxOptimizationIterations:
          maxOptimizationIterations ?? this.maxOptimizationIterations,
      timeLimitMs: timeLimitMs ?? this.timeLimitMs,
      enableForwardChecking:
          enableForwardChecking ?? this.enableForwardChecking,
      enableOptimization: enableOptimization ?? this.enableOptimization,
      enableAdaptiveAI: enableAdaptiveAI ?? this.enableAdaptiveAI,
      penaltyWeights: penaltyWeights ?? this.penaltyWeights,
    );
  }

  Map<String, Object?> toJson() => {
    'workingDays': workingDays,
    'timeSlots': timeSlots.map((s) => s.toJson()).toList(),
    'maxConsecutiveLectures': maxConsecutiveLectures,
    'maxBacktrackIterations': maxBacktrackIterations,
    'maxOptimizationIterations': maxOptimizationIterations,
    'timeLimitMs': timeLimitMs,
    'enableForwardChecking': enableForwardChecking,
    'enableOptimization': enableOptimization,
    'enableAdaptiveAI': enableAdaptiveAI,
    'penaltyWeights': penaltyWeights.toJson(),
  };

  String toJsonString() => jsonEncode(toJson());

  factory ScheduleConfig.fromJsonString(String raw) {
    final decoded = jsonDecode(raw) as Map<String, Object?>;
    return ScheduleConfig.fromJson(decoded);
  }

  factory ScheduleConfig.fromJson(Map<String, Object?> json) {
    final days =
        (json['workingDays'] as List?)?.whereType<String>().toList() ??
        ScheduleConfig.defaults().workingDays;
    final slots =
        (json['timeSlots'] as List?)
            ?.whereType<Map>()
            .map((m) => TimeSlotConfig.fromJson(Map<String, Object?>.from(m)))
            .toList() ??
        ScheduleConfig.defaults().timeSlots;
    final weightsRaw = json['penaltyWeights'];
    final weights = weightsRaw is Map
        ? PenaltyWeights.fromJson(Map<String, Object?>.from(weightsRaw))
        : PenaltyWeights.defaults;

    return ScheduleConfig(
      workingDays: days,
      timeSlots: slots,
      maxConsecutiveLectures:
          (json['maxConsecutiveLectures'] as num?)?.toInt() ?? 3,
      maxBacktrackIterations:
          (json['maxBacktrackIterations'] as num?)?.toInt() ?? 50000,
      maxOptimizationIterations:
          (json['maxOptimizationIterations'] as num?)?.toInt() ?? 600,
      timeLimitMs: (json['timeLimitMs'] as num?)?.toInt() ?? 8000,
      enableForwardChecking: (json['enableForwardChecking'] as bool?) ?? true,
      enableOptimization: (json['enableOptimization'] as bool?) ?? true,
      enableAdaptiveAI: (json['enableAdaptiveAI'] as bool?) ?? true,
      penaltyWeights: weights,
    );
  }
}
