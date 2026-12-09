/// A local calendar day without a time of day or time zone.
class CalendarDate implements Comparable<CalendarDate> {
  const CalendarDate(this.year, this.month, this.day);

  /// The calendar day shown by [time] in its own time zone.
  CalendarDate.of(DateTime time) : this(time.year, time.month, time.day);

  factory CalendarDate.parse(String text) {
    final parts = text.split('-').map(int.parse).toList();
    return CalendarDate(parts[0], parts[1], parts[2]);
  }

  final int year;
  final int month;
  final int day;

  // Arithmetic in UTC, so daylight saving never skips or repeats a day.
  DateTime get _utc => DateTime.utc(year, month, day);

  CalendarDate addDays(int days) =>
      CalendarDate.of(DateTime.utc(year, month, day + days));

  /// Whole days from [other] to this day.
  int daysSince(CalendarDate other) => _utc.difference(other._utc).inDays;

  /// 1 is Monday, 7 is Sunday.
  int get weekday => _utc.weekday;

  bool isBefore(CalendarDate other) => compareTo(other) < 0;
  bool isAfter(CalendarDate other) => compareTo(other) > 0;

  @override
  int compareTo(CalendarDate other) => _utc.compareTo(other._utc);

  @override
  bool operator ==(Object other) =>
      other is CalendarDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  /// `YYYY-MM-DD`, as used in seeds and storage keys.
  @override
  String toString() =>
      '${year.toString().padLeft(4, '0')}-'
      '${month.toString().padLeft(2, '0')}-'
      '${day.toString().padLeft(2, '0')}';
}
