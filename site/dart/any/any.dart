/// Solving and checking puzzles the user typed in. Pure Dart. None of the
/// frozen logic solvers runs here.
library;

import 'bridges.dart';
import 'grid.dart';
import 'mines.dart';
import 'puzzle.dart';
import 'search.dart';

/// Enough for any daily. Running out takes a few seconds in JavaScript.
const int searchBudget = 30000;

AnyPuzzle _read(String kind, Object? input) {
  final map = input is Map ? input : const {};
  return switch (kind) {
    'sudoku' => AnySudoku(map),
    'takuzu' => AnyTakuzu(map),
    'crowns' => AnyCrowns(map),
    'lightsout' => AnyLightsOut(map),
    'bridges' => AnyBridges(map),
    'mines' => AnyMines(map),
    _ => throw ArgumentError.value(kind, 'kind'),
  };
}

/// `{status, solution}`: `unique`, `multiple` (with one of them), `none`,
/// `invalid` (not a puzzle, or it breaks a rule as entered) or `gaveUp` (the
/// [budget] ran out, so nothing is claimed).
Map<String, Object?> solve(
  String kind,
  Object? input, {
  int budget = searchBudget,
}) {
  try {
    final puzzle = _read(kind, input);
    if (puzzle.conflicts(null).isNotEmpty) return answer('invalid');
    return puzzle.solve(Budget(budget));
  } on FormatException {
    return answer('invalid');
  } on GaveUp {
    return answer('gaveUp');
  }
}

/// The cells that break a rule. Throws a [FormatException] if [input] or
/// [board] is not one of [kind].
List<int> conflicts(String kind, Object? input, Object? board) =>
    _read(kind, input).conflicts(board);
