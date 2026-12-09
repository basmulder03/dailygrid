import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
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
  String get title => 'Fake';

  @override
  String get goal => 'Press finish.';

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
  FakeRules rules(String puzzle) => FakeRules();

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

class FakeView extends PuzzleView<String, String> {
  const FakeView({this.id = 'fake', this.icon = 'app'});

  final String id;

  @override
  final String icon;

  @override
  PuzzleKind<String, String> get kind => FakeKind(id: id);

  @override
  List<String> get howTo => const ['Press finish.'];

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
  String get title => 'Fake background';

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

  static const helper = PlayHelper('shout', 'Shout', 'Says it is on.');

  @override
  List<PlayHelper> get helpers => const [helper];

  @override
  Widget board(
    PuzzleRules<String> rules,
    ValueChanged<String> onMove,
    bool Function(PlayHelper helper) isOn,
  ) => Text(isOn(helper) ? 'helper on' : 'helper off');
}
