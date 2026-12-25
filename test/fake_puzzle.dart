import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/l10n/gen/app_localizations.dart';
import 'package:dailygrid/ui/accents.dart';
import 'package:dailygrid/ui/play_helper.dart';
import 'package:dailygrid/ui/puzzle_view.dart';
import 'package:flutter/material.dart';

/// A time-scored stand-in with string moves, to exercise the puzzle contract.
class FakeEngine implements PuzzleEngine<String, String> {
  const FakeEngine();

  @override
  String generate(String seed, Difficulty difficulty) => 'open';

  @override
  bool validate(String puzzle, List<String> moves) => moves.contains('finish');

  @override
  List<String> solve(String puzzle) => ['finish'];

  @override
  RivalResult simulateRival(String puzzle, String seed, int index) =>
      const RivalResult(name: 'Robot', moves: 1, timeMs: 70000);
}

class FakeKind extends PuzzleKind<String, String> {
  const FakeKind({this.id = 'fake'});

  @override
  final String id;

  @override
  List<GeneratorEntry<String, String>> get registry => const [
    GeneratorEntry(launchDate, 1, FakeEngine()),
  ];

  @override
  int get rivalCount => 1;

  @override
  Ranking get ranking => Ranking.timeWithPenalties;

  @override
  bool get explainsHints => false;

  @override
  PuzzleRules<String> rules(String puzzle) => FakeRules();

  @override
  SavedBoard decodeBoard(Object? board, Object? history) =>
      SavedBoard(board as String, List<String>.from(history as List<dynamic>));
}

class FakeRules implements PuzzleRules<String> {
  String _board = 'open';

  @override
  bool get solved => _board == 'done';

  @override
  bool get canUndo => false;

  @override
  MoveResult apply(String move) {
    switch (move) {
      case 'wrong':
        return MoveResult.mistake;
      case 'hint':
        return MoveResult.hint;
      case 'finish':
        _board = 'done';
        return MoveResult.applied;
      default:
        return MoveResult.ignored;
    }
  }

  @override
  bool undo() => false;

  @override
  void restart() => _board = 'open';

  @override
  SavedBoard encode() => SavedBoard(_board, const <String>[]);

  @override
  void restore(SavedBoard saved) => _board = saved.board as String;
}

/// [FakeKind] released the day after [launchDate].
class FakeLaterKind extends FakeKind {
  const FakeLaterKind();

  @override
  List<GeneratorEntry<String, String>> get registry => const [
    GeneratorEntry(CalendarDate(2026, 12, 2), 1, FakeEngine()),
  ];
}

class FakeLaterView extends FakeView {
  const FakeLaterView();

  @override
  PuzzleKind<String, String> get kind => const FakeLaterKind();
}

/// [FakeKind] with rules that defer mistakes.
class FakeDeferringKind extends FakeKind {
  const FakeDeferringKind() : super(id: 'fakedefer');

  @override
  PuzzleRules<String> rules(String puzzle) => FakeDeferringRules();
}

/// Moves are 'finish', or `x` (wrong) or `o` (right) followed by a target digit.
class FakeDeferringRules
    implements PuzzleRules<String>, DefersMistakes<String> {
  /// The wrong targets and the pending one, as `12;2`.
  String _board = ';';
  final _history = <String>[];

  Set<String> get _wrong => _board.split(';').first.split('').toSet();
  String get _pending => _board.split(';').last;

  @override
  bool get solved => _board == 'done';

  @override
  bool get canUndo => _history.isNotEmpty;

  @override
  bool get deferred => true;

  @override
  int targetOf(String move) => move == 'finish' ? 0 : int.parse(move[1]);

  @override
  MoveResult apply(String move) {
    _history.add(_board);
    if (move == 'finish') {
      _board = 'done';
    } else if (move[0] == 'x') {
      _board = '${(_wrong..add(move[1])).join()};${move[1]}';
    } else {
      _board = '${(_wrong..remove(move[1])).join()};';
    }
    return MoveResult.applied;
  }

  @override
  bool settle({int? keep}) {
    if (solved || _pending.isEmpty || _pending == '$keep') return false;
    final counts = _wrong.contains(_pending);
    _board = '${_wrong.join()};';
    return counts;
  }

  @override
  bool undo() {
    if (!canUndo) return false;
    _board = _history.removeLast().split(';').first;
    _board = '$_board;';
    return true;
  }

  @override
  void restart() {
    _board = ';';
    _history.clear();
  }

  @override
  SavedBoard encode() => SavedBoard(_board, List.of(_history));

  @override
  void restore(SavedBoard saved) {
    _board = saved.board as String;
    _history
      ..clear()
      ..addAll(saved.history.cast<String>());
  }
}

class FakeView extends PuzzleView<String, String> {
  const FakeView({this.id = 'fake', this.icon = 'app'});

  final String id;

  @override
  final String icon;

  @override
  PuzzleAccent get accent => PuzzleAccent.sudoku;

  @override
  PuzzleKind<String, String> get kind => FakeKind(id: id);

  @override
  List<String> howTo(AppLocalizations l10n) => const ['Press finish.'];

  @override
  Widget example(BuildContext context) => const Text('finish');

  @override
  Widget board(
    PuzzleRules<String> rules,
    ValueChanged<String> onMove,
    bool Function(PlayHelper helper) isOn,
  ) => Column(
    children: [
      for (final move in ['wrong', 'hint', 'finish'])
        TextButton(onPressed: () => onMove(move), child: Text(move)),
    ],
  );
}

/// [FakeKind] as a puzzle that is made in the background and cached.
class FakeBackgroundKind extends FakeKind {
  const FakeBackgroundKind();

  @override
  String get id => 'fakebg';

  @override
  bool get generatesInBackground => true;

  @override
  Object? encodePuzzle(String puzzle) => puzzle;

  @override
  String decodePuzzle(Object? json, Difficulty difficulty) {
    if (json != 'open') throw const FormatException('not the fake puzzle');
    return json as String;
  }
}

class FakeBackgroundView extends FakeView {
  const FakeBackgroundView();

  @override
  PuzzleKind<String, String> get kind => const FakeBackgroundKind();
}

/// [FakeView] with one helper, shown as text so a test can see it change.
class FakeHelperView extends FakeView {
  const FakeHelperView();

  static final helper = PlayHelper(
    'shout',
    (_) => 'Shout',
    (_) => 'Says it is on.',
  );

  @override
  List<PlayHelper> get helpers => [helper];

  @override
  Widget board(
    PuzzleRules<String> rules,
    ValueChanged<String> onMove,
    bool Function(PlayHelper helper) isOn,
  ) => Text(isOn(helper) ? 'helper on' : 'helper off');
}
