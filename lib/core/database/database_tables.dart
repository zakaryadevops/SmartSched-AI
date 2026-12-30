class DbTables {
  DbTables._();

  static const String teachers = 'teachers';
  static const String courses = 'courses';
  static const String sections = 'sections';
  static const String classrooms = 'classrooms';
  static const String teacherAvailability = 'teacher_availability';
  static const String courseRequirements = 'course_requirements';
  static const String timetableEntries = 'timetable_entries';
  static const String generationHistory = 'generation_history';
  static const String appSettings = 'app_settings';

  static const String settingSeededKey = 'sample_data_seeded';
  static const String settingConfigKey = 'schedule_config';
  static const String settingActiveGenerationKey = 'active_generation_id';
}
