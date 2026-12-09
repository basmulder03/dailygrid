import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/core/crowns_kind.dart';
import 'package:dailygrid/core/lights_out_kind.dart';
import 'package:dailygrid/core/sudoku_kind.dart';
import 'package:dailygrid/core/takuzu_kind.dart';
import 'package:dailygrid/ui/crowns_view.dart';
import 'package:dailygrid/ui/lights_out_view.dart';
import 'package:dailygrid/ui/puzzle_view.dart';
import 'package:dailygrid/ui/sudoku_view.dart';
import 'package:dailygrid/ui/takuzu_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pump.dart';

const _day = CalendarDate(2026, 12, 8);

/// A stored result of an older version: no saved board, no rival counts.
String _result(PuzzleKind<Object?, Object?> kind) =>
    kind.ranking == Ranking.movesThenTime
    ? '{"moves":6,"elapsedMs":42000,"solvedOn":"$_day"}'
    : '{"moves":40,"elapsedMs":300000,"solvedOn":"$_day","mistakes":2,"hints":1}';

Future<Object?> _generate(
  PuzzleKind<Object?, Object?> kind,
  CalendarDate date,
  Difficulty difficulty,
) async => Daily(kind, date, difficulty).puzzle;

Map<String, Object> _stored(PuzzleKind<Object?, Object?> kind) => {
  'seen|howto|${kind.id}': true,
  'result|${kind.id}|$_day|easy': _result(kind),
};

Future<Map<String, Object?>> _snapshot() async {
  final prefs = await SharedPreferences.getInstance();
  return {for (final key in prefs.getKeys()) key: prefs.get(key)};
}

void main() {
  final cases =
      <(PuzzleView<Object?, Object?>, PuzzleKind<Object?, Object?>, int)>[
        (const LightsOutView(), lightsOutKind, 25),
        (const SudokuView(), sudokuKind, 81),
        (const TakuzuView(), takuzuKind, 36),
      ];

  Future<void> open(
    WidgetTester tester,
    PuzzleView<Object?, Object?> view,
    PuzzleKind<Object?, Object?> kind, {
    double width = 360,
    Map<String, Object> extra = const {},
  }) async {
    await pumpPhone(
      tester,
      prefs: {..._stored(kind), ...extra},
      puzzles: [view],
      generate: _generate,
      width: width,
    );
    await openDifficulty(tester, kind.id);
    await tapAndSettle(tester, find.byKey(const ValueKey('difficulty-easy')));
  }

  for (final (view, kind, cells) in cases) {
    group(kind.title, () {
      testWidgets('opens read-only, shows board and result, writes nothing', (
        tester,
      ) async {
        // A replay that was left unfinished stays where it is, too.
        final extra = {'game|${kind.id}|$_day|easy': 'unreadable'};
        await open(tester, view, kind, extra: extra);
        final before = await _snapshot();
        expect(find.text('Solved · read only'), findsOneWidget);
        expect(find.text('Simulated rival'), findsNWidgets(5));
        expect(find.text('Your first solve'), findsOneWidget);
        for (final label in ['Undo', 'Restart', 'Hint', 'Puzzle settings']) {
          expect(find.byTooltip(label), findsNothing);
        }
        expect(find.textContaining('Time '), findsNothing);
        expect(find.text('Play again'), findsNothing);
        expect(find.byType(BackButton), findsOneWidget);

        if (kind == lightsOutKind) {
          expect(find.byIcon(Icons.lightbulb), findsNothing);
          expect(find.byIcon(Icons.circle_outlined), findsNWidgets(cells));
        } else {
          for (var i = 0; i < cells; i++) {
            expect(
              find.descendant(
                of: find.byKey(ValueKey('cell-$i')),
                matching: find.byType(Text),
              ),
              findsOneWidget,
              reason: 'cell $i is filled',
            );
          }
          expect(find.byKey(const ValueKey('key-1')), findsNothing);
        }

        // Input is ignored.
        final tap = find.byKey(const ValueKey('cell-0'));
        await tester.tap(tap, warnIfMissed: false);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
        await tester.pumpAndSettle();
        expect(find.textContaining('Moves '), findsNothing);
        expect(find.text('Solved · read only'), findsOneWidget);

        // Leaving changes nothing either.
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(await _snapshot(), before);
        expect(await _snapshot(), {..._stored(kind), ...extra});
      });

      for (final dark in [false, true]) {
        for (final width in [360.0, 800.0]) {
          testWidgets(
            'fits at ${width.round()} dp, 2x text, ${dark ? 'dark' : 'light'}',
            (tester) async {
              tester.platformDispatcher.textScaleFactorTestValue = 2;
              tester.platformDispatcher.platformBrightnessTestValue = dark
                  ? Brightness.dark
                  : Brightness.light;
              addTearDown(tester.platformDispatcher.clearAllTestValues);
              await open(tester, view, kind, width: width);
              expect(find.text('Solved · read only'), findsOneWidget);
              // An overflow would have failed the test by now.
              expect(tester.takeException(), isNull);
            },
          );
        }
      }
    });
  }

  group('Crowns', () {
    // The first day Crowns exists, and a clock after it.
    final day = crownsReleaseDate;
    final stored = {
      'seen|howto|crowns': true,
      'result|crowns|$day|easy': _result(
        crownsKind,
      ).replaceAll(_day.toString(), day.toString()),
      'game|crowns|$day|easy': 'unreadable',
    };

    Future<void> openSolved(WidgetTester tester, {double width = 360}) async {
      await pumpPhone(
        tester,
        prefs: stored,
        puzzles: const [CrownsView()],
        generate: _generate,
        width: width,
        clock: () => DateTime(day.year, day.month, day.day, 12),
      );
      await openDifficulty(tester, 'crowns');
      await tapAndSettle(tester, find.byKey(const ValueKey('difficulty-easy')));
    }

    testWidgets(
      'opens read-only with crowns and region letters, writes nothing',
      (tester) async {
        await openSolved(tester);
        final before = await _snapshot();
        expect(find.text('Solved · read only'), findsOneWidget);
        expect(find.text('Simulated rival'), findsNWidgets(5));
        for (final label in [
          'Undo',
          'Restart',
          'Hint',
          'Notes',
          'Puzzle settings',
        ]) {
          expect(find.byTooltip(label), findsNothing);
        }
        expect(find.byKey(const ValueKey('key-1')), findsNothing);
        expect(find.textContaining('Time '), findsNothing);
        expect(find.text('Play again'), findsNothing);

        // One letter per region, drawn on the finished board.
        final puzzle = Daily(crownsKind, day, Difficulty.easy).puzzle;
        for (var r = 0; r < puzzle.size; r++) {
          expect(
            find.byKey(ValueKey('region-${String.fromCharCode(65 + r)}')),
            findsOneWidget,
          );
        }
        expect(find.byType(CustomPaint), findsAtLeastNWidgets(puzzle.size));

        // Input is ignored.
        await tester.tap(
          find.byKey(const ValueKey('cell-0')),
          warnIfMissed: false,
        );
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
        await tester.pumpAndSettle();
        expect(find.text('Solved · read only'), findsOneWidget);

        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(await _snapshot(), before);
        expect(await _snapshot(), stored);
      },
    );

    for (final dark in [false, true]) {
      testWidgets('fits at 360 dp, 2x text, ${dark ? 'dark' : 'light'}', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        tester.platformDispatcher.platformBrightnessTestValue = dark
            ? Brightness.dark
            : Brightness.light;
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        await openSolved(tester);
        expect(find.text('Solved · read only'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
