import 'package:dailygrid/core/bridges_kind.dart';
import 'package:dailygrid/core/grid.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/core/crowns_kind.dart';
import 'package:dailygrid/core/sudoku_kind.dart';
import 'package:dailygrid/core/takuzu_kind.dart';
import 'package:dailygrid/ui/bridges_view.dart';
import 'package:dailygrid/ui/crowns_view.dart';
import 'package:dailygrid/ui/puzzle_view.dart';
import 'package:dailygrid/ui/sudoku_view.dart';
import 'package:dailygrid/ui/takuzu_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'pump.dart';

void main() {
  final cases = <(PuzzleView<Object?, Object?>, PuzzleKind<Object?, GridMove>)>[
    (const SudokuView(), sudokuKind),
    (const TakuzuView(), takuzuKind),
    (const CrownsView(), crownsKind),
  ];
  for (final (view, kind) in cases) {
    for (final brightness in Brightness.values) {
      testWidgets(
        '${kind.id}: the hint panel fits 360x640 at 2x text, ${brightness.name}',
        (tester) async {
          final semantics = tester.ensureSemantics();
          tester.platformDispatcher.platformBrightnessTestValue = brightness;
          addTearDown(tester.platformDispatcher.clearAllTestValues);
          final model = await pumpPhone(
            tester,
            prefs: {'seen|howto|${kind.id}': true},
            clock: () => DateTime(2026, 12, 12, 12),
            textScale: 2,
            puzzles: [view],
          );
          await openDifficulty(tester, kind.id);
          final easy = find.byKey(const ValueKey('difficulty-easy'));
          await tester.ensureVisible(easy);
          await tester.pumpAndSettle();
          await tester.tap(easy);
          await tester.pump();
          for (var i = 0; i < 2000; i++) {
            if (model.dailies.ready(kind, model.today, Difficulty.easy) !=
                null) {
              break;
            }
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 10)),
            );
            await tester.pump();
          }
          await tester.pumpAndSettle();

          const tips = ['Notes', 'Hint', 'Undo', 'Restart', 'Puzzle settings'];
          List<Rect> actions() => [
            for (final tip in tips)
              if (find.byTooltip(tip).evaluate().isNotEmpty)
                tester.getRect(find.byTooltip(tip)),
          ];
          final hint = find.byTooltip('Hint');
          await tester.ensureVisible(hint);
          await tester.pumpAndSettle();
          final before = actions();
          expect(before.length, greaterThanOrEqualTo(3));
          expect(
            {for (final r in before) r.center.dy.round()},
            hasLength(1),
            reason: 'one row of icon buttons',
          );
          final board = tester.getRect(find.byKey(const ValueKey('cell-0')));
          // Only Sudoku has keys.
          final key = find.byKey(const ValueKey('key-1'));
          final keys = key.evaluate().isEmpty ? null : tester.getRect(key);

          await tester.tap(hint);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('Hints 1'), findsOneWidget);
          expect(find.text('Fill it in'), findsOneWidget);
          expect(find.text('Close'), findsOneWidget);
          expect(find.bySemanticsLabel(RegExp('hint target')), findsOneWidget);
          expect(
            tester.getRect(find.byKey(const ValueKey('cell-0'))),
            board,
            reason: 'the board does not move',
          );
          expect(actions(), before, reason: 'the action row does not move');
          if (keys != null) {
            expect(
              tester.getRect(key),
              keys,
              reason: 'the keys keep their space',
            );
          }
          final panel = tester.getRect(
            find
                .ancestor(
                  of: find.text('Fill it in'),
                  matching: find.byType(Material),
                )
                .first,
          );
          expect(panel.top, greaterThanOrEqualTo(board.bottom));
          expect(panel.bottom, lessThanOrEqualTo(before.first.top + 0.01));
          // Spoken as one piece of text, naming the cell.
          expect(
            find.bySemanticsLabel(RegExp(r'row \d+, column \d+')),
            findsWidgets,
          );

          await tapAndSettle(tester, find.text('Fill it in'));
          expect(find.text('Fill it in'), findsNothing);
          expect(find.text('Hints 1'), findsOneWidget);
          expect(
            find.bySemanticsLabel(RegExp(', hint, locked')),
            findsOneWidget,
          );

          // Closing instead still counts the hint, and fills nothing more.
          await tapAndSettle(tester, hint);
          expect(find.text('Hints 2'), findsOneWidget);
          await tapAndSettle(tester, find.text('Close'));
          expect(find.text('Fill it in'), findsNothing);
          expect(find.text('Hints 2'), findsOneWidget);
          expect(
            find.bySemanticsLabel(RegExp(', hint, locked')),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
          semantics.dispose();
        },
      );
    }
  }

  for (final brightness in Brightness.values) {
    testWidgets(
      'bridges: the hint panel fits 360x640 at 2x text, ${brightness.name}',
      (tester) async {
        final semantics = tester.ensureSemantics();
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        await pumpPhone(
          tester,
          prefs: {'seen|howto|bridges': true},
          clock: () => DateTime(2026, 12, 12, 12),
          textScale: 2,
          puzzles: const [BridgesView()],
          generate: (kind, date, difficulty) async =>
              Daily(kind, date, difficulty).puzzle,
        );
        await openDifficulty(tester, bridgesKind.id);
        await tapAndSettle(
          tester,
          find.byKey(const ValueKey('difficulty-easy')),
        );
        final hint = find.byTooltip('Hint');
        await tester.ensureVisible(hint);
        await tester.pumpAndSettle();
        final sea = find.byKey(const ValueKey('bridges-sea'));
        final board = tester.getRect(sea);
        final row = tester.getRect(hint);

        await tester.tap(hint);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Hints 1'), findsOneWidget);
        expect(find.bySemanticsLabel(RegExp('hint target')), findsOneWidget);
        expect(tester.getRect(sea), board, reason: 'the board does not move');
        expect(tester.getRect(hint), row, reason: 'the row does not move');

        await tapAndSettle(tester, find.text('Fill it in'));
        expect(find.text('Fill it in'), findsNothing);
        expect(find.bySemanticsLabel(RegExp(', hint, locked')), findsOneWidget);

        await tapAndSettle(tester, hint);
        await tapAndSettle(tester, find.text('Close'));
        expect(find.text('Hints 2'), findsOneWidget);
        expect(find.bySemanticsLabel(RegExp(', hint, locked')), findsOneWidget);
        expect(tester.takeException(), isNull);
        semantics.dispose();
      },
    );
  }
}
