/// Sudoku as a [PuzzleKind]: its rules of play, not its generator.
library;

import 'grid.dart';
import 'grid_rules.dart';
import 'puzzle.dart';
import 'registry.dart';
import 'sudoku.dart';

const sudokuKind = SudokuKind();

class SudokuKind extends PuzzleKind<SudokuPuzzle, GridMove> {
  const SudokuKind();

  @override
  String get id => 'sudoku';

  @override
  String get title => 'Sudoku';

  @override
  String get goal => 'Fill every row, column and box with 1 to 9.';

  @override
  List<GeneratorEntry<SudokuPuzzle, GridMove>> get registry => sudokuRegistry;

  @override
  int get rivalCount => SudokuV1.rivalCount;

  @override
  bool get generatesInBackground => true;

  @override
  Ranking get ranking => Ranking.timeWithPenalties;

  @override
  GridRules rules(SudokuPuzzle puzzle) => GridRules(
    givens: puzzle.givens,
    solution: puzzle.solution,
    symbols: 9,
    notesAllowed: true,
    nextHint: sudokuHint,
  );

  @override
  SavedBoard decodeBoard(Object? board, Object? history) =>
      GridRules.decode(board, history, sizes: const {81}, symbols: 9);
}
