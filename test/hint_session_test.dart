import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/grid.dart';
import 'package:dailygrid/core/grid_rules.dart';
import 'package:dailygrid/core/hint.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/core/sudoku_kind.dart';
import 'package:dailygrid/data/app_model.dart';
import 'package:dailygrid/data/game_session.dart';
import 'package:dailygrid/data/progress_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A stopwatch that only moves when told to.
class _Watch implements Stopwatch {
  int ms = 0;
  bool _running = false;

  void advance(int by) {
    if (_running) ms += by;
  }

  @override
  void start() => _running = true;
  @override
  void stop() => _running = false;
  @override
  void reset() => ms = 0;
  @override
  bool get isRunning => _running;
  @override
  int get elapsedMilliseconds => ms;
  @override
  Duration get elapsed => Duration(milliseconds: ms);
  @override
  int get elapsedMicroseconds => ms * 1000;
  @override
  int get elapsedTicks => ms * 1000;
  @override
  int get frequency => 1000000;
}

const _date = CalendarDate(2026, 12, 8);

void main() {
  late _Watch watch;
  late SharedPreferences prefs;
  late AppModel model;

  Future<GameSession<Object?, Object?>> start() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    watch = _Watch();
    model = AppModel(
      ProgressStore(prefs),
      clock: () => DateTime(2026, 12, 8, 12),
      stopwatch: () => watch,
    );
    final session = GameSession<Object?, Object?>(
      model,
      Daily(sudokuKind, _date, Difficulty.easy),
    );
    session.resume();
    watch.advance(1000);
    return session;
  }

  GridRules rulesOf(GameSession<Object?, Object?> s) => s.rules as GridRules;

  test('showing a hint counts it once, moves stay, the timer stops', () async {
    final s = await start();
    s.showHint();
    final hint = s.openHint!;
    expect(hint.kind, HintKind.place);
    expect(s.hints, 1);
    expect(s.moves, 0);
    expect(rulesOf(s).cells[hint.cell], 0, reason: 'not filled yet');
    watch.advance(5000);
    expect(s.elapsedMs, 1000);
    // Showing it again does not count again.
    s.showHint();
    expect(s.hints, 1);
    expect(identical(s.openHint, hint), isTrue);
  });

  test('the timer stays stopped through hold, release and resume', () async {
    final s = await start();
    s.showHint();
    s.hold();
    s.release();
    s.resume();
    watch.advance(3000);
    expect(s.elapsedMs, 1000);
    expect(watch.isRunning, isFalse);
    // Held and open: closing it keeps it stopped until released.
    s.hold();
    s.closeHint();
    watch.advance(3000);
    expect(s.elapsedMs, 1000);
    s.release();
    watch.advance(2000);
    expect(s.elapsedMs, 3000);
  });

  test('filling in places and locks the cell, adds no hint, resumes', () async {
    final s = await start();
    s.showHint();
    final hint = s.openHint!;
    s.fillHint();
    expect(s.openHint, isNull);
    expect(s.hints, 1);
    expect(s.mistakes, 0);
    final rules = rulesOf(s);
    expect(rules.cells[hint.cell], hint.value);
    expect(rules.isHinted(hint.cell), isTrue);
    watch.advance(2000);
    expect(s.elapsedMs, 3000);
  });

  test('closing keeps the count and the board, and resumes', () async {
    final s = await start();
    final before = List.of(rulesOf(s).cells);
    s.showHint();
    s.closeHint();
    expect(s.openHint, isNull);
    expect(s.hints, 1);
    expect(s.moves, 0);
    expect(rulesOf(s).cells, before);
    watch.advance(2000);
    expect(s.elapsedMs, 3000);
  });

  test(
    'a wrong entry gets a conflict hint that counts and fills nothing',
    () async {
      final s = await start();
      final rules = rulesOf(s);
      final cell = [
        for (var c = 0; c < 81; c++)
          if (!rules.isGiven(c)) c,
      ].first;
      s.press(GridMove.enter(cell, rules.solution[cell] % 9 + 1));
      final before = List.of(rules.cells);
      s.showHint();
      expect(s.openHint!.kind, HintKind.conflict);
      expect(s.hints, 1);
      s.fillHint();
      expect(rules.cells, before);
      expect(rules.isHinted(cell), isFalse);
      expect(s.openHint, isNull);
    },
  );

  test('restart and replay clear an open hint and resume', () async {
    final s = await start();
    s.showHint();
    s.restart();
    expect(s.openHint, isNull);
    watch.advance(1000);
    expect(s.elapsedMs, 2000);
    s.showHint();
    s.replay();
    expect(s.openHint, isNull);
  });

  test('the hint count is saved and restored', () async {
    final s = await start();
    s.showHint();
    s.fillHint();
    s.showHint();
    s.pause();
    expect(s.hints, 2);
    final again = GameSession<Object?, Object?>(
      model,
      Daily(sudokuKind, _date, Difficulty.easy),
    );
    expect(again.hints, 2);
    expect(again.openHint, isNull);
    expect(rulesOf(again).isHinted(s.openHint!.cell), isFalse);
  });

  test('a shown hint is saved even before any move', () async {
    final s = await start();
    s.showHint();
    expect(s.moves, 0);
    final again = GameSession<Object?, Object?>(
      model,
      Daily(sudokuKind, _date, Difficulty.easy),
    );
    expect(again.hints, 1);
  });

  test('a shown hint is saved with no time on the clock either', () async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    watch = _Watch();
    model = AppModel(
      ProgressStore(prefs),
      clock: () => DateTime(2026, 12, 8, 12),
      stopwatch: () => watch,
    );
    final s = GameSession<Object?, Object?>(
      model,
      Daily(sudokuKind, _date, Difficulty.easy),
    );
    expect(s.elapsedMs, 0);
    s.showHint();
    final again = GameSession<Object?, Object?>(
      model,
      Daily(sudokuKind, _date, Difficulty.easy),
    );
    expect(again.hints, 1);
  });

  test('undo is off while a hint is open and the board stays', () async {
    final s = await start();
    final rules = rulesOf(s);
    final cell = [
      for (var c = 0; c < 81; c++)
        if (!rules.isGiven(c)) c,
    ].first;
    s.press(GridMove.enter(cell, rules.solution[cell]));
    expect(s.canUndo, isTrue);
    s.showHint();
    expect(s.canUndo, isFalse);
    final before = List.of(rules.cells);
    final moves = s.moves;
    s.undo();
    expect(rules.cells, before);
    expect(s.moves, moves);
    expect(s.openHint, isNotNull);
    s.closeHint();
    expect(s.canUndo, isTrue);
  });
}
