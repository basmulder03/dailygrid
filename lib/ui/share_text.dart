import '../core/calendar_date.dart';
import '../core/puzzle.dart';
import '../data/progress_store.dart';
import 'format.dart';

/// What sharing a solve sends. It is not given the puzzle or the board, so it
/// cannot give anything of the solution away.
String shareText({
  required String title,
  required CalendarDate date,
  required Difficulty difficulty,
  required SolveResult result,
}) {
  final mistakes = result.mistakes;
  final hints = result.hints;
  final beaten = result.rivalsBeaten;
  final rivals = result.rivalCount;
  // Only puzzles ranked on moves store neither mistakes nor hints.
  final score = mistakes == null && hints == null
      ? '${result.moves} moves'
      : resultStats(
          Ranking.timeWithPenalties,
          RivalResult(
            name: 'You',
            moves: result.moves,
            timeMs: result.elapsedMs,
            mistakes: mistakes ?? 0,
            hints: hints ?? 0,
          ),
        ).split('\n').last;
  return [
    'Dailygrid',
    '$title, ${difficultyName(difficulty)}',
    longDate(date),
    'Time ${duration(result.elapsedMs)}',
    score,
    if (beaten != null && rivals != null)
      'Beat $beaten of $rivals simulated rivals',
  ].join('\n');
}
