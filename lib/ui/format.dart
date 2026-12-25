import 'package:intl/intl.dart';

import '../core/calendar_date.dart';
import '../core/puzzle.dart';
import '../data/unlock.dart';
import '../l10n/gen/app_localizations.dart';

DateTime _dateTime(CalendarDate date) =>
    DateTime.utc(date.year, date.month, date.day);

String longDate(AppLocalizations l10n, CalendarDate date) =>
    l10n.longDate(_dateTime(date));

String weekdayShort(AppLocalizations l10n, CalendarDate date) =>
    l10n.weekdayShort(_dateTime(date));

String monthShort(AppLocalizations l10n, CalendarDate date) =>
    l10n.monthShort(_dateTime(date));

String dayOfMonth(AppLocalizations l10n, CalendarDate date) =>
    l10n.dayOfMonth(_dateTime(date));

String difficultyName(AppLocalizations l10n, Difficulty difficulty) =>
    switch (difficulty) {
      Difficulty.easy => l10n.difficultyEasy,
      Difficulty.medium => l10n.difficultyMedium,
      Difficulty.hard => l10n.difficultyHard,
    };

/// Why a difficulty is locked.
String lockMessage(AppLocalizations l10n, Lock lock) {
  final needs = lock.needs;
  return needs == null ? l10n.lockNotReleased : l10n.lockSolveFirst(needs.name);
}

String duration(AppLocalizations l10n, int ms) {
  final total = ms ~/ 1000;
  final hours = total ~/ 3600;
  final plain = NumberFormat('0', l10n.localeName);
  final padded = NumberFormat('00', l10n.localeName);
  final minutes = (total ~/ 60) % 60;
  final seconds = padded.format(total % 60);
  if (hours == 0) {
    return l10n.durationMinutes(plain.format(minutes), seconds);
  }
  return l10n.durationHours(
    plain.format(hours),
    padded.format(minutes),
    seconds,
  );
}

/// The counts shown beside the time while playing.
List<String> playingStats(
  AppLocalizations l10n,
  Ranking ranking, {
  required int moves,
  required int mistakes,
  required int hints,
}) => switch (ranking) {
  Ranking.movesThenTime => [l10n.statMoves(moves)],
  Ranking.timeWithPenalties => [
    l10n.statMistakes(mistakes),
    l10n.statHints(hints),
  ],
};

/// The raw numbers of a finished solve, as [ranking] compares them; on two
/// lines where the ranking has penalties, unless [inline].
String resultStats(
  AppLocalizations l10n,
  Ranking ranking,
  RivalResult r, {
  bool inline = false,
}) {
  final time = duration(l10n, r.timeMs);
  if (ranking == Ranking.movesThenTime) return l10n.resultMoves(r.moves, time);
  final counts = l10n.mistakesAndHints(r.mistakes, r.hints);
  return inline
      ? l10n.resultTimedInline(time, counts)
      : l10n.resultTimed(time, counts);
}
