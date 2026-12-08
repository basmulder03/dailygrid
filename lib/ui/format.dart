import '../core/calendar_date.dart';
import '../core/puzzle.dart';

const weekdayNames = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

const monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

String longDate(CalendarDate date) =>
    '${weekdayNames[date.weekday - 1]} ${date.day} '
    '${monthNames[date.month - 1]} ${date.year}';

String difficultyName(Difficulty difficulty) => switch (difficulty) {
  Difficulty.easy => 'Easy',
  Difficulty.medium => 'Medium',
  Difficulty.hard => 'Hard',
};

String duration(int ms) {
  final total = ms ~/ 1000;
  final hours = total ~/ 3600;
  final minutes = (total ~/ 60) % 60;
  final seconds = (total % 60).toString().padLeft(2, '0');
  if (hours == 0) return '$minutes:$seconds';
  return '$hours:${minutes.toString().padLeft(2, '0')}:$seconds';
}

/// The counts shown beside the time while playing.
List<String> playingStats(
  Ranking ranking, {
  required int moves,
  required int mistakes,
  required int hints,
}) => switch (ranking) {
  Ranking.movesThenTime => ['Moves $moves'],
  Ranking.timeWithPenalties => ['Mistakes $mistakes', 'Hints $hints'],
};

String _count(int n, String noun) => '$n $noun${n == 1 ? '' : 's'}';

/// The raw numbers of a finished solve, as [ranking] compares them.
String resultStats(Ranking ranking, RivalResult r) => switch (ranking) {
  Ranking.movesThenTime => '${r.moves} moves, ${duration(r.timeMs)}',
  Ranking.timeWithPenalties =>
    '${duration(r.timeMs)}\n${_count(r.mistakes, 'mistake')}, '
        '${_count(r.hints, 'hint')}',
};
