/// Lights Out as a [PuzzleKind]: its rules of play, not its generator.
library;

import 'hint.dart';
import 'lights_out.dart';
import 'lights_out_explain.dart';
import 'puzzle.dart';
import 'registry.dart';

const lightsOutKind = LightsOutKind();

class LightsOutKind extends PuzzleKind<LightsOutPuzzle, int> {
  const LightsOutKind();

  @override
  String get id => 'lightsout';

  @override
  String get title => 'Lights Out';

  @override
  String get goal => 'Turn every light off.';

  @override
  List<GeneratorEntry<LightsOutPuzzle, int>> get registry => lightsOutRegistry;

  @override
  int get rivalCount => LightsOutV1.rivalCount;

  @override
  Ranking get ranking => Ranking.movesThenTime;

  @override
  bool get explainsHints => true;

  @override
  Object? encodePuzzle(LightsOutPuzzle puzzle) => {
    'board': puzzle.board,
    'optimum': puzzle.optimum,
  };

  @override
  LightsOutPuzzle decodePuzzle(Object? json, Difficulty difficulty) {
    final map = json as Map<String, dynamic>;
    final board = map['board'] as int;
    final optimum = map['optimum'] as int;
    final (low, high) = LightsOutV1.band(difficulty);
    if (board < 0 ||
        board >= 1 << lightsOutCells ||
        optimum < low ||
        optimum > high) {
      throw const FormatException('not a Lights Out of this difficulty');
    }
    final presses = minimalPresses(board);
    if (presses == null || bitCount(presses) != optimum) {
      throw const FormatException('wrong optimum');
    }
    return LightsOutPuzzle(
      board: board,
      optimum: optimum,
      difficulty: difficulty,
    );
  }

  @override
  LightsOutRules rules(LightsOutPuzzle puzzle) => LightsOutRules(puzzle);

  @override
  SavedBoard decodeBoard(Object? board, Object? history) =>
      // Copied, so a wrong element fails here and not at the first undo.
      SavedBoard(board as int, List<int>.from(history as List<dynamic>));

  @override
  String optimumLine(LightsOutPuzzle puzzle) =>
      'Fewest possible moves: ${puzzle.optimum}';
}

class LightsOutRules implements PuzzleRules<int>, ExplainsHints {
  LightsOutRules(this.puzzle) : _board = puzzle.board;

  final LightsOutPuzzle puzzle;
  int _board;

  /// Pressed cells that undo can still take back.
  final List<int> _history = [];

  /// The lit cells, as in [LightsOutPuzzle.board].
  int get board => _board;

  @override
  bool get solved => _board == 0;

  @override
  bool get canUndo => _history.isNotEmpty;

  @override
  MoveResult apply(int cell) {
    _history.add(cell);
    _board ^= toggleMask(cell);
    return MoveResult.applied;
  }

  @override
  HintExplanation? explainHint() => explainLightsOut(_board);

  @override
  MoveResult fillHint(HintExplanation hint) =>
      hint.args['board'] == _board ? apply(hint.cell) : MoveResult.ignored;

  @override
  bool undo() {
    if (!canUndo) return false;
    _board ^= toggleMask(_history.removeLast());
    return true;
  }

  @override
  void restart() {
    _board = puzzle.board;
    _history.clear();
  }

  @override
  SavedBoard encode() => SavedBoard(_board, List<int>.of(_history));

  @override
  void restore(SavedBoard saved) {
    _board = saved.board as int;
    _history
      ..clear()
      ..addAll(saved.history.cast<int>());
  }
}
