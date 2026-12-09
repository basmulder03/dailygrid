/// Takuzu as a [PuzzleKind]: its rules of play, not its generator.
library;

import 'grid.dart';
import 'grid_rules.dart';
import 'puzzle.dart';
import 'registry.dart';
import 'takuzu.dart';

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
  GridRules rules(TakuzuPuzzle puzzle) => GridRules(
    givens: puzzle.givens,
    solution: puzzle.solution,
    symbols: 2,
    nextHint: takuzuHint,
  );

  @override
  SavedBoard decodeBoard(Object? board, Object? history) =>
      GridRules.decode(board, history, sizes: const {36, 64, 100}, symbols: 2);
}
