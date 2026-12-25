import 'package:dailygrid/core/bridges.dart';
import 'package:dailygrid/core/bridges_kind.dart';
import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/crowns.dart';
import 'package:dailygrid/core/crowns_kind.dart';
import 'package:dailygrid/core/grid.dart';
import 'package:dailygrid/core/hint.dart';
import 'package:dailygrid/core/lights_out_kind.dart';
import 'package:dailygrid/core/sudoku_kind.dart';
import 'package:dailygrid/core/takuzu_kind.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/data/app_model.dart';
import 'package:dailygrid/data/progress_store.dart';
import 'package:dailygrid/ui/app.dart';
import 'package:dailygrid/ui/svg_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_puzzle.dart';

void main() {
  test(
    'a kind that explains hints has rules that do, and Lights Out has none',
    () {
      const date = CalendarDate(2026, 12, 12);
      for (final kind in <PuzzleKind<Object?, Object?>>[
        sudokuKind,
        takuzuKind,
        crownsKind,
        bridgesKind,
        lightsOutKind,
      ]) {
        final rules = kind.rules(Daily(kind, date, Difficulty.easy).puzzle);
        expect(rules is ExplainsHints, kind.explainsHints, reason: kind.id);
      }
      expect(lightsOutKind.explainsHints, isFalse);
      for (final kind in <PuzzleKind<Object?, Object?>>[
        sudokuKind,
        takuzuKind,
        crownsKind,
        bridgesKind,
      ]) {
        expect(kind.explainsHints, isTrue, reason: kind.id);
      }
    },
  );

  test('time ranking adds 20 s per mistake and 60 s per hint', () {
    RivalResult r(String name, int ms, {int mistakes = 0, int hints = 0}) =>
        RivalResult(
          name: name,
          moves: 0,
          timeMs: ms,
          mistakes: mistakes,
          hints: hints,
        );
    final rows = [
      r('hint', 1000, hints: 1),
      r('slow', 60999),
      r('mistake', 1000, mistakes: 1),
      r('quick', 20999),
    ]..sort(Ranking.timeWithPenalties.compare);
    expect(
      [for (final row in rows) row.name],
      ['quick', 'mistake', 'slow', 'hint'],
    );
  });

  test('crowns: a saved game and a result are kept per kind', () async {
    SharedPreferences.setMockInitialValues({});
    final store = ProgressStore(await SharedPreferences.getInstance());
    const date = CalendarDate(2026, 12, 12);
    final puzzle = Daily(crownsKind, date, Difficulty.medium).puzzle;
    expect(puzzle, isA<CrownsPuzzle>());
    expect(crownsKind.generatesInBackground, isTrue);
    expect(crownsKind.ranking, Ranking.timeWithPenalties);
    final rules = crownsKind.rules(puzzle);
    // Two crowns in the first row, at least one of them wrong.
    final wrong = puzzle.solution.indexOf(0);
    final other = puzzle.solution.indexOf(0, wrong + 1);
    expect(rules.apply(GridMove.enter(wrong, 1)), MoveResult.applied);
    expect(rules.apply(GridMove.enter(other, 1)), MoveResult.applied);
    expect(rules.settle(), isTrue);
    expect(rules.apply(const GridMove.hint()), MoveResult.hint);
    final saved = rules.encode();
    await store.saveGame(
      date,
      Difficulty.medium,
      SavedGame(
        board: saved.board,
        moves: 2,
        elapsedMs: 5,
        history: saved.history,
        mistakes: 1,
        hints: 1,
      ),
      kind: crownsKind,
    );
    final back = store.savedGame(date, Difficulty.medium, kind: crownsKind)!;
    final again = crownsKind.rules(puzzle)
      ..restore(crownsKind.decodeBoard(back.board, back.history));
    expect(again.encode().board, saved.board);
    expect(store.savedGame(date, Difficulty.medium), isNull);
    await store.recordResult(
      date,
      Difficulty.medium,
      SolveResult(
        moves: 2,
        elapsedMs: 5,
        solvedOn: date,
        mistakes: 1,
        hints: 1,
      ),
      kind: crownsKind,
    );
    expect(store.result(date, Difficulty.medium, kind: crownsKind), isNotNull);
    expect(store.result(date, Difficulty.medium), isNull);
    // A board of another size is not a Crowns save.
    expect(
      () => crownsKind.decodeBoard({
        'cells': List.filled(16, 0),
        'notes': List.filled(16, 0),
        'hinted': <int>[],
        'wrong': <int>[],
      }, <Object>[]),
      throwsFormatException,
    );
  });

  test('bridges: a saved game is kept per kind', () async {
    SharedPreferences.setMockInitialValues({});
    final store = ProgressStore(await SharedPreferences.getInstance());
    const date = CalendarDate(2026, 12, 12);
    final puzzle = Daily(bridgesKind, date, Difficulty.medium).puzzle;
    expect(bridgesKind.generatesInBackground, isTrue);
    expect(bridgesKind.ranking, Ranking.timeWithPenalties);
    final rules = bridgesKind.rules(puzzle);
    // Two bridges to an island numbered 1 are too many.
    final wrong = puzzle.map.edges.indexWhere(
      (e) => puzzle.map.numbers[e.$1] == 1 || puzzle.map.numbers[e.$2] == 1,
    );
    expect(rules.apply(BridgeMove(wrong, 2)), MoveResult.applied);
    expect(rules.settle(), isTrue);
    final saved = rules.encode();
    await store.saveGame(
      date,
      Difficulty.medium,
      SavedGame(
        board: saved.board,
        moves: 1,
        elapsedMs: 5,
        history: saved.history,
        mistakes: 1,
        hints: 0,
      ),
      kind: bridgesKind,
    );
    final back = store.savedGame(date, Difficulty.medium, kind: bridgesKind)!;
    final again = bridgesKind.rules(puzzle)
      ..restore(bridgesKind.decodeBoard(back.board, back.history));
    expect(again.encode().board, saved.board);
    expect(store.savedGame(date, Difficulty.medium, kind: crownsKind), isNull);
  });

  testWidgets('another puzzle plays through the same screens', (tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.runAsync(() => SvgIcons.load(rootBundle));
    SharedPreferences.setMockInitialValues({'seen|howto|fake': true});
    final prefs = await SharedPreferences.getInstance();
    final model = AppModel(
      ProgressStore(prefs),
      clock: () => DateTime(2026, 12, 8, 12),
    );
    await tester.pumpWidget(
      DailygridApp(model: model, puzzles: const [FakeView()]),
    );

    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    expect(find.text('Fake'), findsOneWidget);
    expect(find.text('Lights Out'), findsNothing);
    await tap(find.byKey(const ValueKey('tile-fake')));
    await tap(find.byKey(const ValueKey('difficulty-easy')));
    expect(find.text('Fake, Easy'), findsOneWidget);
    await tap(find.text('wrong'));
    await tap(find.text('hint'));
    expect(find.text('Mistakes 1'), findsOneWidget);
    expect(find.text('Hints 1'), findsOneWidget);
    expect(
      prefs.getString('game|fake|2026-12-08|easy'),
      matches(
        r'^\{"board":"open","moves":2,"elapsedMs":\d+,"history":\[\],'
        r'"mistakes":1,"hints":1\}$',
      ),
    );

    // Leaving and coming back keeps the counts.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tap(find.byKey(const ValueKey('tile-fake')));
    await tap(find.byKey(const ValueKey('difficulty-easy')));
    expect(find.text('Mistakes 1'), findsOneWidget);
    await tap(find.text('finish'));

    expect(
      prefs.getString('result|fake|2026-12-08|easy'),
      matches(
        r'^\{"moves":3,"elapsedMs":\d+,"solvedOn":"2026-12-08",'
        r'"mistakes":1,"hints":1\}$',
      ),
    );
    expect(find.textContaining('Fewest possible'), findsNothing);
    expect(find.textContaining('20 s per mistake'), findsOneWidget);
    expect(find.textContaining('\n1 mistake, 1 hint'), findsOneWidget);
    expect(find.text('Simulated rival'), findsOneWidget);
    // 90 s clean beats a quick solve with 80 s of penalties.
    expect(
      tester.getTopLeft(find.text('Robot')).dy,
      lessThan(tester.getTopLeft(find.text('You')).dy),
    );
    // A solve of any puzzle counts for the streak.
    expect(model.store.sameDaySolves(), {const CalendarDate(2026, 12, 8)});
    expect(
      Daily(const FakeKind(), launchDate, Difficulty.hard).seed,
      'dg1|fake|v1|2026-12-01|hard',
    );
  });
}
