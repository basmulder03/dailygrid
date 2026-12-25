/// Takuzu as a [PuzzleKind]: its rules of play, not its generator.
library;

import 'grid.dart';
import 'grid_rules.dart';
import 'puzzle.dart';
import 'registry.dart';
import 'takuzu.dart';
import 'takuzu_explain.dart';

const takuzuKind = TakuzuKind();

class TakuzuKind extends PuzzleKind<TakuzuPuzzle, GridMove> {
  const TakuzuKind();

  @override
  String get id => 'takuzu';

  @override
  String get title => 'Takuzu';

  @override
  String get goal => 'Fill the grid with 0s and 1s.';

  @override
  List<GeneratorEntry<TakuzuPuzzle, GridMove>> get registry => takuzuRegistry;

  @override
  int get rivalCount => TakuzuV1.rivalCount;

  @override
  bool get generatesInBackground => true;

  @override
  Ranking get ranking => Ranking.timeWithPenalties;

  @override
  bool get explainsHints => true;

  @override
  Object? encodePuzzle(TakuzuPuzzle puzzle) => {
    'givens': puzzle.givens,
    'bank': puzzle.fromBank,
  };

  @override
  TakuzuPuzzle decodePuzzle(Object? json, Difficulty difficulty) {
    final map = json as Map<String, dynamic>;
    final givens = List<int>.from(map['givens'] as List<dynamic>);
    final fromBank = map['bank'] as bool;
    final size = takuzuSize(difficulty);
    if (givens.length != size * size || givens.any((v) => v < 0 || v > 2)) {
      throw const FormatException('not a Takuzu board');
    }
    final analysis = analyseTakuzu(givens);
    if (!analysis.solved ||
        analysis.level != difficulty.index + 1 ||
        !isTakuzuSolution(analysis.values) ||
        [
          for (var i = 0; i < givens.length; i++)
            givens[i] != 0 && givens[i] != analysis.values[i],
        ].contains(true)) {
      throw const FormatException('not a Takuzu of this difficulty');
    }
    return TakuzuPuzzle(
      givens: givens,
      solution: analysis.values,
      difficulty: difficulty,
      steps: analysis.steps,
      fromBank: fromBank,
    );
  }

  @override
  GridRules rules(TakuzuPuzzle puzzle) => GridRules(
    givens: puzzle.givens,
    solution: puzzle.solution,
    symbols: 2,
    nextHint: takuzuHint,
    explain: explainTakuzu,
    clashes: takuzuClashes,
    deferred: true,
  );

  @override
  SavedBoard decodeBoard(Object? board, Object? history) =>
      GridRules.decode(board, history, sizes: const {36, 64, 100}, symbols: 2);
}
