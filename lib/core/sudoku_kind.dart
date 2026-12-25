/// Sudoku as a [PuzzleKind]: its rules of play, not its generator.
library;

import 'grid.dart';
import 'grid_rules.dart';
import 'puzzle.dart';
import 'registry.dart';
import 'sudoku.dart';
import 'sudoku_explain.dart';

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
  bool get explainsHints => true;

  @override
  Object? encodePuzzle(SudokuPuzzle puzzle) => {
    'givens': puzzle.givens,
    'bank': puzzle.fromBank,
  };

  @override
  SudokuPuzzle decodePuzzle(Object? json, Difficulty difficulty) {
    final map = json as Map<String, dynamic>;
    final givens = List<int>.from(map['givens'] as List<dynamic>);
    final fromBank = map['bank'] as bool;
    if (givens.length != 81 || givens.any((v) => v < 0 || v > 9)) {
      throw const FormatException('not a Sudoku board');
    }
    final analysis = analyseSudoku(givens);
    if (!analysis.solved ||
        analysis.level != difficulty.index + 1 ||
        [
          for (var i = 0; i < 81; i++)
            givens[i] != 0 && givens[i] != analysis.values[i],
        ].contains(true)) {
      throw const FormatException('not a Sudoku of this difficulty');
    }
    return SudokuPuzzle(
      givens: givens,
      solution: analysis.values,
      difficulty: difficulty,
      steps: analysis.steps,
      fromBank: fromBank,
    );
  }

  @override
  GridRules rules(SudokuPuzzle puzzle) => GridRules(
    givens: puzzle.givens,
    solution: puzzle.solution,
    symbols: 9,
    notesAllowed: true,
    nextHint: sudokuHint,
    explain: explainSudoku,
    clashes: sudokuClashes,
    deferred: true,
  );

  @override
  SavedBoard decodeBoard(Object? board, Object? history) =>
      GridRules.decode(board, history, sizes: const {81}, symbols: 9);
}
