import 'dart:io';

import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/lights_out.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/data/app_model.dart';
import 'package:dailygrid/data/game_session.dart';
import 'package:dailygrid/data/progress_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const today = CalendarDate(2026, 12, 8);

Future<ProgressStore> emptyStore() async {
  SharedPreferences.setMockInitialValues({});
  return ProgressStore(await SharedPreferences.getInstance());
}

SolveResult solvedOn(CalendarDate date, {int moves = 5}) =>
    SolveResult(moves: moves, elapsedMs: 1000, solvedOn: date);

void main() {
  group('streak', () {
    final yesterday = today.addDays(-1);
    final before = today.addDays(-2);

    test('counts consecutive days up to today or yesterday', () {
      expect(currentStreak({}, today), 0);
      expect(currentStreak({today}, today), 1);
      expect(currentStreak({yesterday, before}, today), 2);
      expect(currentStreak({today, yesterday, before}, today), 3);
      expect(currentStreak({before}, today), 0);
      expect(currentStreak({today, before}, today), 1);
    });

    test('crosses month and year ends', () {
      const newYear = CalendarDate(2027, 1, 1);
      expect(
        currentStreak({newYear, const CalendarDate(2026, 12, 31)}, newYear),
        2,
      );
    });

    test('ignores puzzles solved on another day', () async {
      final store = await emptyStore();
      await store.recordResult(today, Difficulty.easy, solvedOn(today));
      await store.recordResult(yesterday, Difficulty.easy, solvedOn(today));
      expect(store.sameDaySolves(), {today});
    });
  });

  test('a replay never overwrites the first result', () async {
    final store = await emptyStore();
    await store.recordResult(today, Difficulty.hard, solvedOn(today));
    await store.recordResult(
      today,
      Difficulty.hard,
      solvedOn(today.addDays(1), moves: 1),
    );
    final result = store.result(today, Difficulty.hard)!;
    expect(result.moves, 5);
    expect(result.solvedOn, today);
    expect(store.result(today, Difficulty.easy), isNull);
  });

  test('an unfinished game comes back, restart keeps the moves', () async {
    final store = await emptyStore();
    final model = AppModel(store, clock: () => DateTime(2026, 12, 8, 12));
    final daily = DailyPuzzle(today, Difficulty.medium);
    final solution = daily.puzzle;
    final first = GameSession(model, daily);
    first.press(0);
    first.press(1);
    first.undo();
    first.pause();

    final second = GameSession(model, daily);
    expect(second.moves, 3);
    expect(second.board, solution.board ^ toggleMask(0));
    expect(second.canUndo, isTrue);
    second.restart();
    expect(second.board, solution.board);
    expect(second.moves, 3);

    final third = GameSession(model, daily);
    expect(third.board, solution.board);
    expect(third.moves, 3);
    expect(third.canUndo, isFalse);
  });

  test('time carries over and a replay keeps the first result', () async {
    final store = await emptyStore();
    var now = DateTime(2026, 12, 8, 23, 59);
    final model = AppModel(store, clock: () => now);
    final daily = DailyPuzzle(today, Difficulty.easy);
    await store.saveGame(
      today,
      Difficulty.easy,
      SavedGame(
        board: daily.puzzle.board,
        moves: 2,
        elapsedMs: 60000,
        history: const [],
      ),
    );
    final session = GameSession(model, daily);
    expect(session.elapsedMs, 60000);
    // Finished after midnight: solved, but not on the puzzle's own date.
    now = DateTime(2026, 12, 9, 0, 1);
    for (final cell in cellsOf(minimalPresses(daily.puzzle.board)!)) {
      session.press(cell);
    }
    expect(session.solved, isTrue);
    expect(session.result!.moves, 2 + daily.puzzle.optimum);
    expect(session.result!.elapsedMs, greaterThanOrEqualTo(60000));
    expect(session.result!.solvedOn, today.addDays(1));
    expect(store.savedGame(today, Difficulty.easy), isNull);
    expect(store.sameDaySolves(), isEmpty);

    session.replay();
    for (final cell in cellsOf(minimalPresses(daily.puzzle.board)!)) {
      session.press(cell);
    }
    expect(session.moves, daily.puzzle.optimum);
    expect(session.result!.moves, 2 + daily.puzzle.optimum);
  });

  test('a replay never hides the first result', () async {
    final store = await emptyStore();
    final model = AppModel(store, clock: () => DateTime(2026, 12, 8, 12));
    final daily = DailyPuzzle(today, Difficulty.easy);
    await store.recordResult(today, Difficulty.easy, solvedOn(today));

    // Left untouched, after some time on the clock: nothing is saved.
    final untouched = GameSession(model, daily)..replay();
    sleep(const Duration(milliseconds: 5));
    untouched.pause();
    expect(store.savedGame(today, Difficulty.easy), isNull);

    final unfinished = GameSession(model, daily)..replay();
    unfinished.press(0);
    unfinished.pause();

    final reopened = GameSession(model, daily);
    expect(reopened.solved, isTrue);
    expect(reopened.moves, 5);
    expect(reopened.result!.moves, 5);

    // The unfinished replay carries on from where it was left.
    reopened.replay();
    reopened.pause();
    expect(reopened.solved, isFalse);
    expect(reopened.moves, 1);
    expect(reopened.board, daily.puzzle.board ^ toggleMask(0));
    expect(reopened.canUndo, isTrue);
  });

  group('unreadable entries', () {
    final daily = DailyPuzzle(today, Difficulty.easy);
    const resultKey = 'result|lightsout|2026-12-08|easy';
    const gameKey = 'game|lightsout|2026-12-08|easy';

    Future<SharedPreferences> prefsWith(Map<String, Object> values) async {
      SharedPreferences.setMockInitialValues(values);
      return SharedPreferences.getInstance();
    }

    test('are skipped when reading results', () async {
      for (final bad in <Object>[
        'not json',
        '[]',
        '{"moves":"5"}',
        '{"moves":5,"elapsedMs":1,"solvedOn":"soon"}',
        7,
      ]) {
        final store = ProgressStore(await prefsWith({resultKey: bad}));
        expect(store.result(today, Difficulty.easy), isNull, reason: '$bad');
        expect(store.sameDaySolves(), isEmpty, reason: '$bad');
      }
    });

    test('with a bad key do not hide the other days', () async {
      final prefs = await prefsWith({
        'result|lightsout|someday|easy': '{}',
        'result|lightsout|2026-12-08': '{}',
        'result|lightsout|2026-12-08|extreme': '{}',
      });
      final store = ProgressStore(prefs);
      await store.recordResult(today, Difficulty.hard, solvedOn(today));
      expect(store.sameDaySolves(), {today});
    });

    test('are skipped when reading an unfinished game', () async {
      for (final bad in <Object>[
        'not json',
        '{"board":1}',
        '{"board":1,"moves":1,"elapsedMs":1,"history":["0"]}',
        7,
      ]) {
        final store = ProgressStore(await prefsWith({gameKey: bad}));
        expect(store.savedGame(today, Difficulty.easy), isNull, reason: '$bad');
      }
    });

    test('a bad result is kept and the puzzle stays playable', () async {
      final prefs = await prefsWith({resultKey: 'not json'});
      final model = AppModel(
        ProgressStore(prefs),
        clock: () => DateTime(2026, 12, 8, 12),
      );
      final session = GameSession(model, daily);
      for (final cell in cellsOf(minimalPresses(daily.puzzle.board)!)) {
        session.press(cell);
      }
      expect(session.solved, isTrue);
      expect(session.result!.moves, daily.puzzle.optimum);
      expect(prefs.getString(resultKey), 'not json');

      // A longer replay: the first solve stays on screen.
      session.replay();
      session.press(0);
      session.press(0);
      for (final cell in cellsOf(minimalPresses(daily.puzzle.board)!)) {
        session.press(cell);
      }
      expect(session.solved, isTrue);
      expect(session.moves, daily.puzzle.optimum + 2);
      expect(session.result!.moves, daily.puzzle.optimum);
      expect(prefs.getString(resultKey), 'not json');
    });
  });

  test('the day rolls over and the selection follows today', () async {
    var now = DateTime(2026, 12, 8, 23, 59);
    final model = AppModel(await emptyStore(), clock: () => now);
    expect(model.selected, today);
    now = DateTime(2026, 12, 9);
    model.refreshDay();
    expect(model.selected, today.addDays(1));

    model.select(launchDate);
    now = DateTime(2026, 12, 10);
    model.refreshDay();
    expect(model.selected, launchDate);
    model.select(const CalendarDate(2027, 5, 1));
    expect(model.selected, const CalendarDate(2026, 12, 10));
    model.select(const CalendarDate(2025, 5, 1));
    expect(model.selected, launchDate);
  });
}
