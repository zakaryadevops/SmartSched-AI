import 'dart:async';
import 'dart:isolate';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/app_database.dart';
import '../../../models/classroom.dart';
import '../../../models/course.dart';
import '../../../models/generation_history.dart';
import '../../../models/schedule_config.dart';
import '../../../models/scheduling_result.dart';
import '../../../models/section.dart';
import '../../../models/teacher.dart';
import '../../../models/timetable_entry.dart';
import '../../data/scheduling_repository.dart';
import '../../engine/constraint_validator.dart';
import '../../engine/optimization_engine.dart';
import '../../engine/scheduling_coordinator.dart';
import '../../engine/scheduling_models.dart';

enum AppDestination {
  dashboard('Dashboard', 'Overview & readiness'),
  teachers('Teachers', 'Faculty & availability'),
  courses('Courses', 'Subjects & assignments'),
  classrooms('Classrooms', 'Rooms & laboratories'),
  sections('Sections', 'Student cohorts'),
  config('Configuration', 'Days, slots & limits'),
  generator('Generator', 'Run & view timetable'),
  analytics('Analytics', 'Fitness & Adaptive AI');

  final String label;
  final String subtitle;
  const AppDestination(this.label, this.subtitle);
}

class AppDataState {
  final bool isLoading;
  final bool isGenerating;
  final double generationProgress;
  final String generationStatus;
  final String? errorMessage;
  final List<Teacher> teachers;
  final List<Course> courses;
  final List<StudentSection> sections;
  final List<Classroom> classrooms;
  final List<CourseRequirement> requirements;
  final ScheduleConfig config;
  final List<GenerationHistoryItem> history;
  final String? activeGenerationId;
  final List<TimetableEntry> activeEntries;
  final SchedulingResult? latestResult;
  final SchedulingResult? previousResult;
  final ValidationReport? activeValidation;
  final SoftPenaltyBreakdown? activeBreakdown;
  final List<TeacherWorkloadSummary> activeWorkloads;
  final int regenerationCount;

  const AppDataState({
    this.isLoading = true,
    this.isGenerating = false,
    this.generationProgress = 0,
    this.generationStatus = '',
    this.errorMessage,
    this.teachers = const [],
    this.courses = const [],
    this.sections = const [],
    this.classrooms = const [],
    this.requirements = const [],
    required this.config,
    this.history = const [],
    this.activeGenerationId,
    this.activeEntries = const [],
    this.latestResult,
    this.previousResult,
    this.activeValidation,
    this.activeBreakdown,
    this.activeWorkloads = const [],
    this.regenerationCount = 0,
  });

  factory AppDataState.initial() =>
      AppDataState(config: ScheduleConfig.defaults());

  SchedulingInput toSchedulingInput() => SchedulingInput(
    teachers: teachers,
    courses: courses,
    sections: sections,
    classrooms: classrooms,
    requirements: requirements,
    config: config,
  );

  int get totalRequiredLectures =>
      requirements.fold<int>(0, (sum, r) => sum + r.weeklyLectures);

  int get scheduledLectures => activeEntries.length;

  GenerationHistoryItem? get activeHistoryItem {
    if (activeGenerationId == null) return null;
    for (final h in history) {
      if (h.id == activeGenerationId) return h;
    }
    return null;
  }

  GenerationHistoryItem? get bestHistoryItem {
    if (history.isEmpty) return null;
    final complete = history.where((h) => h.isComplete).toList();
    final pool = complete.isNotEmpty ? complete : history;
    final sorted = List<GenerationHistoryItem>.from(pool)
      ..sort((a, b) => b.fitnessScore.compareTo(a.fitnessScore));
    return sorted.first;
  }

  AppDataState copyWith({
    bool? isLoading,
    bool? isGenerating,
    double? generationProgress,
    String? generationStatus,
    String? errorMessage,
    bool clearError = false,
    List<Teacher>? teachers,
    List<Course>? courses,
    List<StudentSection>? sections,
    List<Classroom>? classrooms,
    List<CourseRequirement>? requirements,
    ScheduleConfig? config,
    List<GenerationHistoryItem>? history,
    String? activeGenerationId,
    bool clearActiveGeneration = false,
    List<TimetableEntry>? activeEntries,
    SchedulingResult? latestResult,
    bool clearLatestResult = false,
    SchedulingResult? previousResult,
    ValidationReport? activeValidation,
    bool clearActiveValidation = false,
    SoftPenaltyBreakdown? activeBreakdown,
    bool clearActiveBreakdown = false,
    List<TeacherWorkloadSummary>? activeWorkloads,
    int? regenerationCount,
  }) {
    return AppDataState(
      isLoading: isLoading ?? this.isLoading,
      isGenerating: isGenerating ?? this.isGenerating,
      generationProgress: generationProgress ?? this.generationProgress,
      generationStatus: generationStatus ?? this.generationStatus,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      teachers: teachers ?? this.teachers,
      courses: courses ?? this.courses,
      sections: sections ?? this.sections,
      classrooms: classrooms ?? this.classrooms,
      requirements: requirements ?? this.requirements,
      config: config ?? this.config,
      history: history ?? this.history,
      activeGenerationId: clearActiveGeneration
          ? null
          : (activeGenerationId ?? this.activeGenerationId),
      activeEntries: activeEntries ?? this.activeEntries,
      latestResult: clearLatestResult
          ? null
          : (latestResult ?? this.latestResult),
      previousResult: previousResult ?? this.previousResult,
      activeValidation: clearActiveValidation
          ? null
          : (activeValidation ?? this.activeValidation),
      activeBreakdown: clearActiveBreakdown
          ? null
          : (activeBreakdown ?? this.activeBreakdown),
      activeWorkloads: activeWorkloads ?? this.activeWorkloads,
      regenerationCount: regenerationCount ?? this.regenerationCount,
    );
  }
}

final selectedDestinationProvider =
    NotifierProvider<SelectedDestinationNotifier, AppDestination>(
      SelectedDestinationNotifier.new,
    );

class SelectedDestinationNotifier extends Notifier<AppDestination> {
  @override
  AppDestination build() => AppDestination.dashboard;

  void goTo(AppDestination dest) => state = dest;
}

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError(
    'appDatabaseProvider must be overridden in ProviderScope.',
  );
});

final schedulingRepositoryProvider = Provider<SchedulingRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return SchedulingRepository(db);
});

final appControllerProvider = NotifierProvider<AppController, AppDataState>(
  AppController.new,
);

class AppController extends Notifier<AppDataState> {
  static const OptimizationEngine _optimizer = OptimizationEngine();

  SchedulingRepository get _repo => ref.read(schedulingRepositoryProvider);

  @override
  AppDataState build() {
    Future.microtask(loadAll);
    return AppDataState.initial();
  }

  Future<void> loadAll() async {
    try {
      state = state.copyWith(isLoading: true, clearError: true);
      final teachers = await _repo.getTeachers();
      final courses = await _repo.getCourses();
      final sections = await _repo.getSections();
      final classrooms = await _repo.getClassrooms();
      final requirements = await _repo.getCourseRequirements();
      final config = await _repo.getScheduleConfig();
      final history = await _repo.getGenerationHistory();
      var activeId = await _repo.getActiveGenerationId();

      if (activeId == null && history.isNotEmpty) {
        activeId = history.first.id;
      }

      var activeEntries = const <TimetableEntry>[];
      if (activeId != null) {
        activeEntries = await _repo.getTimetableEntries(activeId);
      }

      final input = SchedulingInput(
        teachers: teachers,
        courses: courses,
        sections: sections,
        classrooms: classrooms,
        requirements: requirements,
        config: config,
      );

      final validation = activeEntries.isNotEmpty
          ? ConstraintValidator.validateTimetable(
              input: input,
              entries: activeEntries,
            )
          : null;
      final breakdown = activeEntries.isNotEmpty
          ? _optimizer.evaluate(
              input: input,
              entries: activeEntries,
              weights: config.penaltyWeights,
            )
          : null;
      final workloads = activeEntries.isNotEmpty
          ? _optimizer.buildTeacherWorkloads(
              input: input,
              entries: activeEntries,
            )
          : const <TeacherWorkloadSummary>[];

      state = state.copyWith(
        isLoading: false,
        teachers: teachers,
        courses: courses,
        sections: sections,
        classrooms: classrooms,
        requirements: requirements,
        config: config,
        history: history,
        activeGenerationId: activeId,
        clearActiveGeneration: activeId == null,
        activeEntries: activeEntries,
        activeValidation: validation,
        clearActiveValidation: validation == null,
        activeBreakdown: breakdown,
        clearActiveBreakdown: breakdown == null,
        activeWorkloads: workloads,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to load database: $e',
      );
    }
  }

  // ---------------- CRUD: TEACHERS ----------------

  Future<void> saveTeacher(Teacher teacher) async {
    await _repo.saveTeacher(teacher);
    await loadAll();
  }

  Future<void> deleteTeacher(String id) async {
    await _repo.deleteTeacher(id);
    await loadAll();
  }

  // ---------------- CRUD: COURSES ----------------

  Future<void> saveCourse(Course course) async {
    await _repo.saveCourse(course);
    await loadAll();
  }

  Future<void> deleteCourse(String id) async {
    await _repo.deleteCourse(id);
    await loadAll();
  }

  // ---------------- CRUD: SECTIONS ----------------

  Future<void> saveSection(StudentSection section) async {
    await _repo.saveSection(section);
    await loadAll();
  }

  Future<void> deleteSection(String id) async {
    await _repo.deleteSection(id);
    await loadAll();
  }

  // ---------------- CRUD: CLASSROOMS ----------------

  Future<void> saveClassroom(Classroom room) async {
    await _repo.saveClassroom(room);
    await loadAll();
  }

  Future<void> deleteClassroom(String id) async {
    await _repo.deleteClassroom(id);
    await loadAll();
  }

  // ---------------- CRUD: REQUIREMENTS ----------------

  Future<void> saveRequirement(CourseRequirement req) async {
    await _repo.saveCourseRequirement(req);
    await loadAll();
  }

  Future<void> deleteRequirement(String id) async {
    await _repo.deleteCourseRequirement(id);
    await loadAll();
  }

  // ---------------- CONFIG ----------------

  Future<void> saveConfig(ScheduleConfig config) async {
    await _repo.saveScheduleConfig(config);
    await loadAll();
  }

  Future<void> applyAdaptedWeights(PenaltyWeights weights) async {
    final updated = state.config.copyWith(penaltyWeights: weights.clamped());
    await saveConfig(updated);
  }

  // ---------------- RESET SAMPLE DATA ----------------

  Future<void> resetToSampleData() async {
    await _repo.resetToSampleData();
    state = state.copyWith(clearLatestResult: true, regenerationCount: 0);
    await loadAll();
  }

  // ---------------- HISTORY SELECTION ----------------

  Future<void> loadGeneration(String generationId) async {
    await _repo.setActiveGenerationId(generationId);
    final entries = await _repo.getTimetableEntries(generationId);
    final input = state.toSchedulingInput();
    final validation = entries.isNotEmpty
        ? ConstraintValidator.validateTimetable(input: input, entries: entries)
        : null;
    final breakdown = entries.isNotEmpty
        ? _optimizer.evaluate(
            input: input,
            entries: entries,
            weights: state.config.penaltyWeights,
          )
        : null;
    final workloads = entries.isNotEmpty
        ? _optimizer.buildTeacherWorkloads(input: input, entries: entries)
        : const <TeacherWorkloadSummary>[];

    state = state.copyWith(
      activeGenerationId: generationId,
      activeEntries: entries,
      activeValidation: validation,
      clearActiveValidation: validation == null,
      activeBreakdown: breakdown,
      clearActiveBreakdown: breakdown == null,
      activeWorkloads: workloads,
    );
  }

  Future<void> deleteGeneration(String generationId) async {
    await _repo.deleteGeneration(generationId);
    if (state.latestResult?.generationId == generationId) {
      state = state.copyWith(clearLatestResult: true);
    }
    await loadAll();
  }

  // ---------------- TIMETABLE GENERATION ----------------

  Future<SchedulingResult?> generateTimetable({
    bool regenerateVariation = false,
    PenaltyWeights? overrideWeights,
    bool autoSaveComplete = true,
  }) async {
    if (state.isGenerating) return null;

    final input = state.toSchedulingInput();
    final nextRegen = regenerateVariation ? state.regenerationCount + 1 : 0;
    final dayRotation = regenerateVariation
        ? nextRegen %
              (input.config.workingDays.isEmpty
                  ? 1
                  : input.config.workingDays.length)
        : 0;

    final strategyLabel = regenerateVariation
        ? 'MRV + Backtracking (Variation #$nextRegen)'
        : overrideWeights != null
        ? 'Adaptive-Weight MRV Run'
        : 'MRV + Backtracking + Optimization';

    final request = SchedulingPipelineRequest(
      input: input,
      overrideWeights: overrideWeights,
      dayRotationOffset: dayRotation,
      strategyLabel: strategyLabel,
    );

    state = state.copyWith(
      isGenerating: true,
      generationProgress: 0.05,
      generationStatus: 'Preparing scheduling domains...',
      clearError: true,
    );

    try {
      final result = await _runInBackground(
        request,
        onProgress: (msg, progress) {
          state = state.copyWith(
            generationStatus: msg,
            generationProgress: progress,
          );
        },
      );

      final previous = state.latestResult;

      if (autoSaveComplete && result.isComplete) {
        await _repo.saveGenerationResult(result);
        final history = await _repo.getGenerationHistory();
        state = state.copyWith(
          isGenerating: false,
          generationProgress: 1.0,
          generationStatus: 'Complete timetable generated and saved.',
          history: history,
          activeGenerationId: result.generationId,
          activeEntries: result.entries,
          latestResult: result,
          previousResult: previous,
          activeValidation: result.validationReport,
          activeBreakdown: result.finalBreakdown,
          activeWorkloads: result.teacherWorkloads,
          regenerationCount: nextRegen,
        );
      } else {
        state = state.copyWith(
          isGenerating: false,
          generationProgress: 1.0,
          generationStatus: result.isComplete
              ? 'Complete timetable generated.'
              : 'Partial schedule (${result.scheduledLectures}/${result.requiredLectures}).',
          activeEntries: result.entries,
          latestResult: result,
          previousResult: previous,
          activeValidation: result.validationReport,
          activeBreakdown: result.finalBreakdown,
          activeWorkloads: result.teacherWorkloads,
          regenerationCount: nextRegen,
        );
      }

      return result;
    } catch (e) {
      state = state.copyWith(
        isGenerating: false,
        generationProgress: 0,
        generationStatus: '',
        errorMessage: 'Generation failed: $e',
      );
      return null;
    }
  }

  Future<void> saveLatestResult({String? notes}) async {
    final result = state.latestResult;
    if (result == null) return;
    await _repo.saveGenerationResult(result, notes: notes);
    final history = await _repo.getGenerationHistory();
    state = state.copyWith(
      history: history,
      activeGenerationId: result.generationId,
      activeEntries: result.entries,
      activeValidation: result.validationReport,
      activeBreakdown: result.finalBreakdown,
      activeWorkloads: result.teacherWorkloads,
    );
  }

  Future<SchedulingResult> _runInBackground(
    SchedulingPipelineRequest request, {
    required void Function(String message, double progress) onProgress,
  }) async {
    if (kIsWeb) {
      // Yield a frame so progress UI renders before synchronous solve on web.
      await Future<void>.delayed(const Duration(milliseconds: 24));
      return const SchedulingCoordinator().runPipeline(
        request,
        onProgress: onProgress,
      );
    }

    final receivePort = ReceivePort();
    final completer = Completer<SchedulingResult>();

    final sub = receivePort.listen((message) {
      if (message is _ProgressMessage) {
        onProgress(message.label, message.progress);
      } else if (message is SchedulingResult) {
        if (!completer.isCompleted) completer.complete(message);
      } else if (message is String) {
        if (!completer.isCompleted) {
          completer.completeError(Exception(message));
        }
      }
    });

    await Isolate.spawn(
      _isolateEntry,
      _IsolatePayload(request, receivePort.sendPort),
    );

    try {
      return await completer.future;
    } finally {
      await sub.cancel();
      receivePort.close();
    }
  }
}

class _ProgressMessage {
  final String label;
  final double progress;
  const _ProgressMessage(this.label, this.progress);
}

class _IsolatePayload {
  final SchedulingPipelineRequest request;
  final SendPort sendPort;
  const _IsolatePayload(this.request, this.sendPort);
}

void _isolateEntry(_IsolatePayload payload) {
  try {
    final result = const SchedulingCoordinator().runPipeline(
      payload.request,
      onProgress: (msg, progress) {
        payload.sendPort.send(_ProgressMessage(msg, progress));
      },
    );
    payload.sendPort.send(result);
  } catch (e, st) {
    payload.sendPort.send('$e\n$st');
  }
}
