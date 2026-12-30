import 'package:flutter/material.dart';

class AppConstants {
  AppConstants._();

  static const String appName = 'SmartSched AI';
  static const String appSubtitle =
      'Intelligent University Timetable Generator';

  static const List<String> allWeekDays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
  ];

  static const List<String> defaultWorkingDays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
  ];

  static const Map<String, String> dayAbbreviations = {
    'Monday': 'Mon',
    'Tuesday': 'Tue',
    'Wednesday': 'Wed',
    'Thursday': 'Thu',
    'Friday': 'Fri',
    'Saturday': 'Sat',
  };

  /// Accessible, refined academic color palette for course blocks in the grid.
  static const List<int> coursePaletteValues = [
    0xFF1E40AF, // Royal Blue
    0xFF0F766E, // Deep Teal
    0xFF4338CA, // Indigo
    0xFF0369A1, // Ocean Blue
    0xFF6D28D9, // Academic Violet
    0xFF047857, // Forest Green
    0xFFB45309, // Warm Amber
    0xFFBE123C, // Crimson Rose
    0xFF1D4ED8, // Cobalt
    0xFF334155, // Slate Navy
    0xFF0E7490, // Cyan Slate
    0xFF7E22CE, // Deep Purple
  ];

  static Color colorFromHexOrInt(int value) => Color(value);
}
