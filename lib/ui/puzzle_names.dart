import '../core/lights_out.dart';
import '../core/puzzle.dart';
import '../l10n/gen/app_localizations.dart';

/// The localised name of [kind]. A kind without an entry keeps its own.
String puzzleName(AppLocalizations l10n, PuzzleKind<Object?, Object?> kind) =>
    switch (kind.id) {
      'lightsout' => l10n.puzzleNameLightsOut,
      'sudoku' => l10n.puzzleNameSudoku,
      'takuzu' => l10n.puzzleNameTakuzu,
      'crowns' => l10n.puzzleNameCrowns,
      'bridges' => l10n.puzzleNameBridges,
      'mines' => l10n.puzzleNameMines,
      _ => kind.title,
    };

/// The localised one line saying what to do.
String puzzleGoal(AppLocalizations l10n, PuzzleKind<Object?, Object?> kind) =>
    switch (kind.id) {
      'lightsout' => l10n.puzzleGoalLightsOut,
      'sudoku' => l10n.puzzleGoalSudoku,
      'takuzu' => l10n.puzzleGoalTakuzu,
      'crowns' => l10n.puzzleGoalCrowns,
      'bridges' => l10n.puzzleGoalBridges,
      'mines' => l10n.puzzleGoalMines,
      _ => kind.goal,
    };

/// The localised line on the best possible result, or null if there is none.
String? optimumLine(
  AppLocalizations l10n,
  PuzzleKind<Object?, Object?> kind,
  Object? puzzle,
) => switch (kind.id) {
  'lightsout' => l10n.optimumMoves((puzzle as LightsOutPuzzle).optimum),
  _ => kind.optimumLine(puzzle),
};
