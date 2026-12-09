import 'dart:convert';

import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/crowns_kind.dart';
import 'package:dailygrid/core/lights_out_kind.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/core/takuzu_kind.dart';
import 'package:dailygrid/data/app_model.dart';
import 'package:dailygrid/data/progress_store.dart';
import 'package:dailygrid/data/unlock.dart';
import 'package:dailygrid/ui/app.dart';
import 'package:dailygrid/ui/puzzles.dart';
import 'package:dailygrid/ui/svg_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'pump.dart';
import 'package:shared_preferences/shared_preferences.dart';

const today = CalendarDate(2026, 12, 8);

SolveResult solve({int? hints, int? beaten = 5, int? count = 5}) => SolveResult(
  moves: 9,
  elapsedMs: 1000,
  solvedOn: today,
  hints: hints,
  rivalsBeaten: beaten,
  rivalCount: count,
);

Future<AppModel> modelWith() async {
  SharedPreferences.setMockInitialValues({});
  final store = ProgressStore(await SharedPreferences.getInstance());
  return AppModel(store, clock: () => DateTime(2026, 12, 8, 12));
}

Future<void> put(
  AppModel model,
  PuzzleKind<Object?, Object?> kind,
  CalendarDate date,
  Difficulty difficulty,
  SolveResult result,
) => model.store.recordResult(date, difficulty, result, kind: kind);

/// Hard solves on the [n] days before [today].
Future<void> hardStreak(
  AppModel model,
  PuzzleKind<Object?, Object?> kind,
  int n,
  SolveResult Function(int i) make,
) async {
  for (var i = 0; i < n; i++) {
    await put(model, kind, today.addDays(-i - 1), Difficulty.hard, make(i));
  }
}

void main() {
  const lo = lightsOutKind;

  group('order', () {
    test('easy is open, the others wait', () async {
      final model = await modelWith();
      expect(model.lockReason(lo, today, Difficulty.easy), isNull);
      expect(
        model.lockReason(lo, today, Difficulty.medium)!.needs,
        Difficulty.easy,
      );
      expect(
        model.lockReason(lo, today, Difficulty.hard)!.message,
        'Solve Medium first',
      );
    });

    test('solving easy opens medium, then medium opens hard', () async {
      final model = await modelWith();
      await put(model, lo, today, Difficulty.easy, solve());
      expect(model.lockReason(lo, today, Difficulty.medium), isNull);
      expect(model.lockReason(lo, today, Difficulty.hard), isNotNull);
      await put(model, lo, today, Difficulty.medium, solve());
      expect(model.lockReason(lo, today, Difficulty.hard), isNull);
    });

    test('days and kinds do not unlock each other', () async {
      final model = await modelWith();
      await put(model, lo, today, Difficulty.easy, solve());
      expect(
        model.lockReason(lo, today.addDays(-1), Difficulty.medium),
        isNotNull,
      );
      expect(model.lockReason(takuzuKind, today, Difficulty.medium), isNotNull);
    });

    test('a solved level stays open', () async {
      final model = await modelWith();
      await put(model, lo, today, Difficulty.hard, solve());
      expect(model.lockReason(lo, today, Difficulty.hard), isNull);
      expect(model.lockReason(lo, today, Difficulty.medium), isNotNull);
    });
  });

  group('shortcut', () {
    test('five good hard solves open everything, on any day', () async {
      final model = await modelWith();
      await hardStreak(model, lo, 5, (_) => solve(beaten: 3));
      for (final d in Difficulty.values) {
        expect(model.lockReason(lo, today, d), isNull);
        expect(model.lockReason(lo, today.addDays(-30), d), isNull);
      }
    });

    test('four are not enough', () async {
      final model = await modelWith();
      await hardStreak(model, lo, 4, (_) => solve());
      expect(model.lockReason(lo, today, Difficulty.medium), isNotNull);
    });

    test('it is per kind', () async {
      final model = await modelWith();
      await hardStreak(model, lo, 5, (_) => solve());
      expect(model.lockReason(takuzuKind, today, Difficulty.hard), isNotNull);
    });

    test('crowns unlock like the others, per kind', () async {
      final model = await modelWith();
      final day = crownsReleaseDate.addDays(1);
      expect(model.lockReason(crownsKind, day, Difficulty.easy), isNull);
      expect(
        model.lockReason(crownsKind, day, Difficulty.medium)!.needs,
        Difficulty.easy,
      );
      await put(model, crownsKind, day, Difficulty.easy, solve());
      expect(model.lockReason(crownsKind, day, Difficulty.medium), isNull);
      expect(model.lockReason(crownsKind, day, Difficulty.hard), isNotNull);
      expect(model.lockReason(takuzuKind, day, Difficulty.medium), isNotNull);
      for (var i = 0; i < 5; i++) {
        await put(
          model,
          crownsKind,
          crownsReleaseDate.addDays(i),
          Difficulty.hard,
          solve(beaten: 3),
        );
      }
      for (final d in Difficulty.values) {
        expect(model.lockReason(crownsKind, day, d), isNull);
      }
      expect(model.lockReason(takuzuKind, day, Difficulty.hard), isNotNull);
    });

    test(
      'crowns are locked before their release, whatever was solved',
      () async {
        final model = await modelWith();
        final before = crownsReleaseDate.addDays(-1);
        for (final d in Difficulty.values) {
          final lock = model.lockReason(crownsKind, before, d)!;
          expect(lock.needs, isNull);
          expect(lock.message, 'Not released yet');
          expect(model.lockReason(crownsKind, launchDate, d), isNotNull);
        }
        expect(
          model.lockReason(crownsKind, crownsReleaseDate, Difficulty.easy),
          isNull,
        );
        // Even the shortcut does not open a day that has no puzzle.
        for (var i = 0; i < 5; i++) {
          await put(
            model,
            crownsKind,
            crownsReleaseDate.addDays(i),
            Difficulty.hard,
            solve(beaten: 3),
          );
        }
        expect(
          model.lockReason(crownsKind, before, Difficulty.easy),
          isNotNull,
        );
        // The others are unaffected on that same day.
        expect(
          model.lockReason(lightsOutKind, before, Difficulty.easy),
          isNull,
        );
        expect(
          model.lockReason(takuzuKind, launchDate, Difficulty.easy),
          isNull,
        );
      },
    );

    test('too few rivals beaten or a hint breaks it', () async {
      final model = await modelWith();
      await hardStreak(model, lo, 5, (_) => solve(beaten: 2));
      expect(model.lockReason(lo, today, Difficulty.medium), isNotNull);

      final other = await modelWith();
      await hardStreak(other, lo, 5, (i) => solve(hints: i == 2 ? 1 : 0));
      expect(other.lockReason(lo, today, Difficulty.medium), isNotNull);
    });

    test('null hints count as none', () async {
      final model = await modelWith();
      await hardStreak(model, lo, 5, (_) => solve(hints: null));
      expect(model.lockReason(lo, today, Difficulty.medium), isNull);
    });

    test('gained, then lost by a newer bad solve; solved stays open', () async {
      final model = await modelWith();
      await hardStreak(model, lo, 5, (_) => solve());
      await put(model, lo, today.addDays(-9), Difficulty.easy, solve());
      expect(model.lockReason(lo, today, Difficulty.medium), isNull);
      // Today's hard is the newest of the last five and is a bad one.
      await put(model, lo, today, Difficulty.hard, solve(beaten: 0));
      expect(
        model.lockReason(lo, today, Difficulty.medium)!.needs,
        Difficulty.easy,
      );
      expect(model.lockReason(lo, today, Difficulty.hard), isNull);
      expect(
        model.lockReason(lo, today.addDays(-6), Difficulty.hard)!.needs,
        Difficulty.medium,
      );
      expect(
        model.lockReason(lo, today.addDays(-9), Difficulty.medium),
        isNull,
      );
    });
    test('the last five are by day solved, not puzzle day', () async {
      final model = await modelWith();
      final yesterday = today.addDays(-1);
      await hardStreak(
        model,
        lo,
        5,
        (_) => SolveResult(
          moves: 9,
          elapsedMs: 1,
          solvedOn: yesterday,
          rivalsBeaten: 5,
          rivalCount: 5,
        ),
      );
      expect(model.lockReason(lo, today, Difficulty.hard), isNull);
      // An old day, solved today, and bad: it is the newest solve.
      await put(
        model,
        lo,
        today.addDays(-20),
        Difficulty.hard,
        solve(beaten: 0),
      );
      expect(model.lockReason(lo, today, Difficulty.hard), isNotNull);
    });
  });

  group('old results without the rival counts', () {
    test('are counted when the puzzle is at hand', () async {
      final model = await modelWith();
      // 0 moves beats every rival; 9999 moves beats none.
      SolveResult old(int moves) =>
          SolveResult(moves: moves, elapsedMs: 0, solvedOn: today);
      await hardStreak(model, lo, 5, (_) => old(0));
      expect(model.lockReason(lo, today, Difficulty.hard), isNull);
      for (var i = 0; i < 5; i++) {
        model.store.hardResults(lo);
      }
      final bad = await modelWith();
      await hardStreak(bad, lo, 5, (_) => old(9999));
      expect(bad.lockReason(lo, today, Difficulty.hard), isNotNull);
    });

    test('background kinds load the puzzle, then refresh', () async {
      SharedPreferences.setMockInitialValues({});
      final store = ProgressStore(await SharedPreferences.getInstance());
      var calls = 0;
      final model = AppModel(
        store,
        clock: () => DateTime(2026, 12, 8, 12),
        generate: (kind, date, difficulty) async {
          calls++;
          return Daily(kind, date, difficulty).puzzle;
        },
      );
      SolveResult old(int moves) =>
          SolveResult(moves: moves, elapsedMs: 0, solvedOn: today);
      await hardStreak(model, takuzuKind, 5, (_) => old(0));
      // Takuzu is made in the background and nothing is cached.
      expect(model.dailies.ready(takuzuKind, today, Difficulty.hard), isNull);
      var notified = 0;
      model.addListener(() => notified++);
      // Unknown until loaded, and each puzzle is loaded once.
      expect(model.lockReason(takuzuKind, today, Difficulty.hard), isNotNull);
      expect(model.lockReason(takuzuKind, today, Difficulty.hard), isNotNull);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(calls, 5);
      expect(notified, greaterThan(0));
      expect(model.lockReason(takuzuKind, today, Difficulty.hard), isNull);
      expect(calls, 5);
    });

    test('a failing load stays unknown and is not retried', () async {
      SharedPreferences.setMockInitialValues({});
      final store = ProgressStore(await SharedPreferences.getInstance());
      var calls = 0;
      final model = AppModel(
        store,
        clock: () => DateTime(2026, 12, 8, 12),
        generate: (kind, date, difficulty) async {
          calls++;
          throw StateError('no');
        },
      );
      await hardStreak(
        model,
        takuzuKind,
        5,
        (_) => SolveResult(moves: 0, elapsedMs: 0, solvedOn: today),
      );
      expect(model.lockReason(takuzuKind, today, Difficulty.hard), isNotNull);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(model.lockReason(takuzuKind, today, Difficulty.hard), isNotNull);
      expect(calls, 5);
    });

    test('old JSON still reads', () async {
      const lo = lightsOutKind;
      SharedPreferences.setMockInitialValues({
        'result|${lo.id}|2026-12-08|easy': jsonEncode({
          'moves': 3,
          'elapsedMs': 10,
          'solvedOn': '2026-12-08',
        }),
      });
      final store = ProgressStore(await SharedPreferences.getInstance());
      final r = store.result(today, Difficulty.easy, kind: lo)!;
      expect(r.rivalsBeaten, isNull);
      expect(r.rivalCount, isNull);
    });
  });

  test('stored counts survive a round trip', () async {
    final model = await modelWith();
    await put(model, lo, today, Difficulty.hard, solve(beaten: 4, count: 5));
    final r = model.store.result(today, Difficulty.hard, kind: lo)!;
    expect((r.rivalsBeaten, r.rivalCount), (4, 5));
  });

  test('the pure rule', () {
    expect(
      lockFor(Difficulty.hard, solved: (_) => false, shortcut: true),
      isNull,
    );
    expect(Lock(Difficulty.easy).message, 'Solve Easy first');
  });

  testWidgets('locked levels are disabled and say why', (tester) async {
    await tester.runAsync(() => SvgIcons.load(rootBundle));
    SharedPreferences.setMockInitialValues({});
    final store = ProgressStore(await SharedPreferences.getInstance());
    final model = AppModel(store, clock: () => DateTime(2026, 12, 8, 12));
    await tester.pumpWidget(DailygridApp(model: model, puzzles: puzzleViews));
    await tester.pumpAndSettle();
    await tapAndSettle(tester, find.byKey(const ValueKey('tile-lightsout')));
    final medium = find.byKey(const ValueKey('difficulty-medium')).first;
    await tester.ensureVisible(medium);
    expect(find.text('Medium, Solve Easy first'), findsWidgets);
    expect(find.text('Hard, Solve Medium first'), findsWidgets);
    expect(tester.widget<ButtonStyleButton>(medium).onPressed, isNull);
    await tester.tap(medium, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Moves 0'), findsNothing);
  });
}
