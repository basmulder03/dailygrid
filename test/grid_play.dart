/// Rules of play shared by the grid puzzles, run once for each of them.
library;

import 'dart:convert';

import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/grid.dart';
import 'package:dailygrid/core/grid_rules.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/data/app_model.dart';
import 'package:dailygrid/data/game_session.dart';
import 'package:dailygrid/data/progress_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const today = CalendarDate(2026, 12, 8);

void gridPlayTests(PuzzleKind<Object?, GridMove> kind, {required int symbols}) {
  final daily = Daily(kind, today, Difficulty.medium);
  final key = 'game|${kind.id}|$today|medium';

  GridRules fresh() => kind.rules(daily.puzzle) as GridRules;
  List<int> openCells() {
    final rules = fresh();
    return [
      for (var c = 0; c < rules.givens.length; c++)
        if (!rules.isGiven(c)) c,
    ];
  }

  int wrongFor(GridRules rules, int cell) => rules.solution[cell] % symbols + 1;
  // Rules that defer mistakes count only an entry that breaks a rule.
  List<int> mistakeCells() {
    final rules = fresh();
    return [
      for (final c in openCells())
        if (!rules.deferred ||
            rules
                .clashes(List.of(rules.cells)..[c] = wrongFor(rules, c), c)
                .isNotEmpty)
          c,
    ];
  }

  Future<(SharedPreferences, AppModel)> start([
    Map<String, Object> values = const {},
  ]) async {
    SharedPreferences.setMockInitialValues(Map.of(values));
    final prefs = await SharedPreferences.getInstance();
    final model = AppModel(
      ProgressStore(prefs),
      clock: () => DateTime(2026, 12, 8, 12),
    );
    return (prefs, model);
  }

  GameSession<Object?, GridMove> session(AppModel model) =>
      GameSession(model, daily);

  GridRules rulesOf(GameSession<Object?, GridMove> s) => s.rules as GridRules;

  test('a wrong entry counts once, whatever is undone', () async {
    final (_, model) = await start();
    final s = session(model);
    final cell = mistakeCells().first;
    final wrong = wrongFor(rulesOf(s), cell);
    s.press(GridMove.enter(cell, wrong));
    s.settle();
    expect(s.mistakes, 1);
    expect(rulesOf(s).isWrong(cell), isTrue);
    s.press(GridMove.enter(cell, wrong));
    s.undo();
    expect(rulesOf(s).cells[cell], 0);
    s.press(GridMove.enter(cell, wrong));
    s.press(GridMove.enter(cell, 0));
    s.press(GridMove.enter(cell, wrong));
    s.settle();
    s.restart();
    s.press(GridMove.enter(cell, wrong));
    s.settle();
    expect(s.mistakes, 1);
    s.press(GridMove.enter(cell, rulesOf(s).solution[cell]));
    expect(s.mistakes, 1);
    expect(rulesOf(s).isWrong(cell), isFalse);
  });

  test('givens cannot be changed', () {
    final rules = fresh();
    final given = rules.givens.indexWhere((v) => v != 0);
    expect(rules.apply(GridMove.enter(given, 0)), MoveResult.ignored);
  });

  test('a hint fills, locks, counts and survives undo and restart', () async {
    final (_, model) = await start();
    final s = session(model);
    s.press(const GridMove.hint());
    final hint = rulesOf(s).lastHint!;
    expect(hint.technique, isNotEmpty);
    expect(hint.technique, isNot('solution'));
    expect(s.hints, 1);
    expect(s.mistakes, 0);
    expect(rulesOf(s).cells[hint.cell], rulesOf(s).solution[hint.cell]);
    expect(s.canUndo, isFalse);
    s.press(GridMove.enter(hint.cell, 0));
    s.restart();
    expect(rulesOf(s).cells[hint.cell], hint.value);
    expect(rulesOf(s).isHinted(hint.cell), isTrue);
    expect(s.hints, 1);
  });

  test('a hint takes the place of a wrong entry in its cell', () {
    final probe = fresh()..apply(const GridMove.hint());
    final target = probe.lastHint!.cell;
    final rules = fresh();
    rules.apply(GridMove.enter(target, wrongFor(rules, target)));
    rules.apply(const GridMove.hint());
    expect(rules.lastHint!.cell, target);
    expect(rules.isWrong(target), isFalse);
    // The entry before the hint is gone from the history.
    expect(rules.canUndo, isFalse);
  });

  test('hints alone solve the puzzle, wrong entries or not', () {
    final rules = fresh();
    final cell = openCells().last;
    rules.apply(GridMove.enter(cell, wrongFor(rules, cell)));
    var count = 0;
    while (!rules.solved) {
      expect(rules.apply(const GridMove.hint()), MoveResult.hint);
      expect(rules.lastHint!.technique, isNot('solution'));
      expect(++count, lessThanOrEqualTo(openCells().length));
    }
  });

  test('everything survives save and resume, and a replay is fresh', () async {
    final (prefs, model) = await start();
    final first = session(model);
    first.press(const GridMove.hint());
    final hinted = rulesOf(first).lastHint!.cell;
    final cell = mistakeCells().firstWhere((c) => c != hinted);
    final wrong = wrongFor(rulesOf(first), cell);
    first.press(GridMove.enter(cell, wrong));
    first.pause();

    final second = session(model);
    expect(second.mistakes, 1);
    expect(second.hints, 1);
    expect(second.moves, 2);
    expect(second.elapsedMs, greaterThanOrEqualTo(0));
    expect(rulesOf(second).cells[cell], wrong);
    expect(rulesOf(second).isHinted(hinted), isTrue);
    expect(second.canUndo, isTrue);
    second.undo();
    second.press(GridMove.enter(cell, wrong));
    second.settle();
    expect(second.mistakes, 1);

    // The wrong entry first, so no right one clashes with it.
    for (final c in [cell, ...openCells()]) {
      second.press(GridMove.enter(c, rulesOf(second).solution[c]));
    }
    expect(second.solved, isTrue);
    expect(second.result!.mistakes, 1);
    expect(second.result!.hints, 1);
    expect(prefs.getString(key), isNull);

    second.replay();
    expect(second.mistakes, 0);
    expect(second.hints, 0);
    expect(rulesOf(second).isHinted(hinted), isFalse);
    second.press(GridMove.enter(cell, wrong));
    second.settle();
    expect(second.mistakes, 1);
    expect(second.result!.hints, 1);
  });

  test('corrupt saves are rejected, counts and all', () async {
    final (prefs, model) = await start();
    final s = session(model);
    final cell = mistakeCells().first;
    s.press(GridMove.enter(cell, wrongFor(rulesOf(s), cell)));
    s.pause();
    final good = prefs.getString(key)!;
    final given = rulesOf(s).givens.indexWhere((v) => v != 0);
    final size = rulesOf(s).givens.length;

    String broken(void Function(Map<String, dynamic> json) change) {
      final json = jsonDecode(good) as Map<String, dynamic>;
      change(json);
      return jsonEncode(json);
    }

    Map<String, dynamic> board(Map<String, dynamic> json) =>
        json['board'] as Map<String, dynamic>;
    List<dynamic> list(Map<String, dynamic> json, String name) =>
        board(json)[name] as List<dynamic>;

    for (final bad in [
      'not json',
      broken((j) => j['board'] = 1),
      broken((j) => board(j).remove('cells')),
      broken((j) => list(j, 'cells').removeLast()),
      broken((j) => list(j, 'cells')[cell] = symbols + 1),
      broken((j) => list(j, 'cells')[given] = 0),
      broken((j) => list(j, 'notes')[cell] = -1),
      broken((j) => list(j, 'hinted').add(size)),
      broken((j) => list(j, 'hinted').add(cell)),
      broken((j) => list(j, 'wrong').add(given * 16 + 1)),
      broken((j) => j['history'] = [1]),
      broken(
        (j) => j['history'] = [
          [size, 0, 0],
        ],
      ),
      broken((j) => board(j)['cells'] = rulesOf(s).solution),
    ]) {
      await prefs.setString(key, bad);
      final loaded = session(model);
      expect(loaded.mistakes, 0, reason: bad);
      expect(loaded.moves, 0, reason: bad);
      expect(rulesOf(loaded).cells, rulesOf(loaded).givens, reason: bad);
    }
    await prefs.setString(key, good);
    expect(session(model).mistakes, 1);
  });
}
