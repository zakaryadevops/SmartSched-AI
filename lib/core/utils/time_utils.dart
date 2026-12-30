class TimeUtils {
  TimeUtils._();

  static const List<String> _dayOrder = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  static int daySortIndex(String day) {
    final idx = _dayOrder.indexOf(day);
    return idx == -1 ? 99 : idx;
  }

  static String shortDay(String day) {
    if (day.length <= 3) return day;
    return day.substring(0, 3);
  }

  static bool rangesOverlap({
    required int startA,
    required int durationA,
    required int startB,
    required int durationB,
  }) {
    final endA = startA + durationA;
    final endB = startB + durationB;
    return startA < endB && startB < endA;
  }

  static String formatDurationMs(int ms) {
    if (ms < 1000) return '$ms ms';
    final seconds = ms / 1000.0;
    if (seconds < 60) return '${seconds.toStringAsFixed(2)} s';
    final mins = seconds ~/ 60;
    final rem = (seconds % 60).toStringAsFixed(1);
    return '${mins}m ${rem}s';
  }
}
