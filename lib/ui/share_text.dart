import '../core/calendar_date.dart';
import '../core/puzzle.dart';
import '../data/progress_store.dart';
import '../l10n/gen/app_localizations.dart';
import 'format.dart';

/// What sharing a solve sends. It is not given the puzzle or the board, so it
/// cannot give anything of the solution away.
String shareText({
  required AppLocalizations l10n,
  required String title,
  required CalendarDate date,
  required Difficulty difficulty,
  required SolveResult result,
}) {
  final mistakes = result.mistakes;
  final hints = result.hints;
  final beaten = result.rivalsBeaten;
  final rivals = result.rivalCount;
  // Only puzzles ranked on moves store no mistakes; their moves include hints.
  final score = mistakes == null
      ? l10n.moveCount(result.moves)
      : l10n.mistakesAndHints(mistakes, hints ?? 0);
  return [
    l10n.appTitle,
    l10n.puzzleTitle(title, difficultyName(l10n, difficulty)),
    longDate(l10n, date),
    l10n.statTime(duration(l10n, result.elapsedMs)),
    score,
    if (beaten != null && rivals != null)
      l10n.shareRivalsBeaten(beaten, rivals),
  ].join('\n');
}
