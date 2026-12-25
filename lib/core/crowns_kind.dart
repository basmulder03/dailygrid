/// Crowns as a [PuzzleKind]: its rules of play, not its generator.
library;

import 'crowns.dart';
import 'crowns_explain.dart';
import 'grid.dart';
import 'grid_rules.dart';
import 'puzzle.dart';
import 'registry.dart';

const crownsKind = CrownsKind();

class CrownsKind extends PuzzleKind<CrownsPuzzle, GridMove> {
  const CrownsKind();

  @override
  String get id => 'crowns';

  @override
  String get title => 'Crowns';

  @override
  String get goal => 'Place one crown in every row, column and region.';

  @override
  List<GeneratorEntry<CrownsPuzzle, GridMove>> get registry => crownsRegistry;

  @override
  int get rivalCount => CrownsV1.rivalCount;

  @override
  bool get generatesInBackground => true;

  @override
  Ranking get ranking => Ranking.timeWithPenalties;

  @override
  bool get explainsHints => true;

  @override
  Object? encodePuzzle(CrownsPuzzle puzzle) => {
    'regions': puzzle.regions,
    'bank': puzzle.fromBank,
  };

  @override
  CrownsPuzzle decodePuzzle(Object? json, Difficulty difficulty) {
    final map = json as Map<String, dynamic>;
    final regions = List<int>.from(map['regions'] as List<dynamic>);
    final fromBank = map['bank'] as bool;
    final size = crownsSize(difficulty);
    if (regions.length != size * size ||
        regions.any((v) => v < 0 || v >= size)) {
      throw const FormatException('not a Crowns board');
    }
    final analysis = analyseCrowns(regions);
    if (!analysis.solved ||
        analysis.level != difficulty.index + 1 ||
        !isCrownsSolution(regions, analysis.values)) {
      throw const FormatException('not a Crowns of this difficulty');
    }
    return CrownsPuzzle(
      regions: regions,
      solution: analysis.values,
      difficulty: difficulty,
      steps: analysis.steps,
      fromBank: fromBank,
    );
  }

  /// The crowns are entered with symbol 1; the pencil note is the "no crown"
  /// mark.
  @override
  GridRules rules(CrownsPuzzle puzzle) => CrownsRules(puzzle);

  @override
  SavedBoard decodeBoard(Object? board, Object? history) =>
      GridRules.decode(board, history, sizes: const {36, 49, 64}, symbols: 1);
}

/// The rules of play of one Crowns board, which also knows its regions so that
/// the board can draw them.
class CrownsRules extends GridRules {
  CrownsRules(CrownsPuzzle puzzle)
    : regions = puzzle.regions,
      super(
        givens: List.filled(puzzle.regions.length, 0),
        solution: puzzle.solution,
        symbols: 1,
        nextHint: (board) => crownsHint(puzzle.regions, board),
        explain: (board) => explainCrowns(puzzle.regions, board),
        clashes: (board, cell) => crownsClashes(puzzle.regions, board, cell),
        notesAllowed: true,
        deferred: true,
      );

  /// The region number of every cell.
  final List<int> regions;
}
