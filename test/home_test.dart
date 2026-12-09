import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/ui/crowns_view.dart';
import 'package:dailygrid/ui/lights_out_view.dart';
import 'package:dailygrid/ui/sudoku_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_puzzle.dart';
import 'pump.dart';

Finder tile(String id) => find.byKey(ValueKey('tile-$id'));
Finder marker(String id) => find.byKey(ValueKey('tile-marker-$id'));
Finder inTile(String id, String text) =>
    find.descendant(of: tile(id), matching: find.text(text));

const _saved = {
  'game|sudoku|2026-12-08|easy':
      '{"board":[],"moves":1,"elapsedMs":1,"history":[]}',
  'result|lightsout|2026-12-08|easy':
      '{"moves":1,"elapsedMs":1,"solvedOn":"2026-12-08"}',
  'result|lightsout|2026-12-08|medium':
      '{"moves":1,"elapsedMs":1,"solvedOn":"2026-12-08"}',
  'result|lightsout|2026-12-08|hard':
      '{"moves":1,"elapsedMs":1,"solvedOn":"2026-12-08"}',
};

void main() {
  testWidgets('a saved game shows a marker and Continue, others Play or Done', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpPhone(
      tester,
      textScale: 2,
      prefs: _saved,
      puzzles: const [LightsOutView(), SudokuView(), FakeView()],
    );
    expect(marker('sudoku'), findsOneWidget);
    expect(marker('lightsout'), findsNothing);
    expect(marker('fake'), findsNothing);
    expect(inTile('sudoku', 'Continue'), findsOneWidget);
    expect(inTile('lightsout', 'Done'), findsOneWidget);
    expect(inTile('fake', 'Play'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Sudoku, 0 of 3 solved, in progress'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Lights Out, 3 of 3 solved'), findsOneWidget);

    // The strip marks the day with the game, not the one before.
    expect(find.byKey(const ValueKey('day-marker-2026-12-08')), findsOneWidget);
    expect(find.byKey(const ValueKey('day-marker-2026-12-07')), findsNothing);
    expect(
      find.bySemanticsLabel(
        'Tuesday 8 December 2026, today, partly solved, unfinished game',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('the streak is shown once, in the strip row above the tiles', (
    tester,
  ) async {
    await pumpPhone(
      tester,
      textScale: 2,
      prefs: _saved,
      puzzles: const [LightsOutView(), SudokuView()],
    );
    final streak = find.byKey(const ValueKey('streak'));
    expect(streak, findsOneWidget);
    expect(find.textContaining('Streak'), findsNothing);
    expect(find.text('Today'), findsNothing);
    final strip = tester.getRect(find.byKey(const ValueKey('date-strip')));
    final chip = tester.getRect(streak);
    expect(chip.left, greaterThanOrEqualTo(strip.right));
    expect(chip.center.dy, inInclusiveRange(strip.top, strip.bottom));
    expect(
      chip.bottom,
      lessThanOrEqualTo(tester.getTopLeft(tile('lightsout')).dy),
    );
  });

  testWidgets('leaving a started game updates the tile and the strip', (
    tester,
  ) async {
    await pumpPhone(
      tester,
      prefs: {'seen|howto|lightsout': true},
      puzzles: const [LightsOutView()],
    );
    expect(marker('lightsout'), findsNothing);
    expect(find.byKey(const ValueKey('day-marker-2026-12-08')), findsNothing);
    await openDifficulty(tester, 'lightsout');
    await tapAndSettle(tester, find.byKey(const ValueKey('difficulty-easy')));
    await tapAndSettle(tester, find.byKey(const ValueKey('cell-0')));
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(marker('lightsout'), findsOneWidget);
    expect(inTile('lightsout', 'Continue'), findsOneWidget);
    expect(find.byKey(const ValueKey('day-marker-2026-12-08')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a solved puzzle opens read-only from its tile', (tester) async {
    await pumpPhone(
      tester,
      textScale: 2,
      prefs: {..._saved, 'seen|howto|lightsout': true},
      puzzles: const [LightsOutView()],
    );
    await openDifficulty(tester, 'lightsout');
    expect(find.text('Easy, solved'), findsOneWidget);
    await tapAndSettle(tester, find.byKey(const ValueKey('difficulty-easy')));
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Scoreboard'), findsOneWidget);
    expect(find.text('Moves 0'), findsNothing);
  });

  group('Crowns, released on 10 December', () {
    final crownsTile = tile('crowns');
    Finder day(String d) => find.byKey(ValueKey('day-$d'));

    testWidgets('before its release the tile says why and opens nothing', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpPhone(
        tester,
        textScale: 2,
        puzzles: const [SudokuView(), CrownsView()],
      );
      // Today is 8 December here.
      expect(crownsTile, findsOneWidget);
      expect(
        find.descendant(
          of: crownsTile,
          matching: find.textContaining('Arrives on Thursday 10 December 2026'),
        ),
        findsOneWidget,
      );
      expect(inTile('crowns', 'Play'), findsNothing);
      expect(marker('crowns'), findsNothing);
      expect(
        find.bySemanticsLabel(RegExp('Crowns, not released yet')),
        findsOneWidget,
      );
      await tester.ensureVisible(crownsTile);
      await tester.tap(crownsTile);
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      // Another puzzle opens as before.
      await openDifficulty(tester, 'sudoku');
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });

    testWidgets(
      'from the release day it is a normal tile, past days stay out',
      (tester) async {
        final model = await pumpPhone(
          tester,
          prefs: {'seen|howto|crowns': true},
          clock: () => DateTime(2026, 12, 12, 12),
          puzzles: const [CrownsView()],
        );
        expect(inTile('crowns', 'Play'), findsOneWidget);
        await tapAndSettle(tester, day('2026-12-09'));
        expect(find.textContaining('Arrives on'), findsOneWidget);
        expect(inTile('crowns', 'Play'), findsNothing);
        await tester.tap(crownsTile);
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsNothing);
        model.select(crownsReleaseDate);
        await tester.pumpAndSettle();
        expect(find.textContaining('Arrives on'), findsNothing);
        await openDifficulty(tester, 'crowns');
        expect(find.text('Crowns'), findsWidgets);
        expect(find.byKey(const ValueKey('difficulty-easy')), findsOneWidget);
      },
    );

    testWidgets('the sheet never offers an unreleased day', (tester) async {
      final model = await pumpPhone(
        tester,
        clock: () => DateTime(2026, 12, 12, 12),
        puzzles: const [CrownsView()],
      );
      model.select(model.today.addDays(-5));
      await tester.pumpAndSettle();
      expect(
        model
            .lockReason(
              const CrownsView().kind,
              model.selected,
              Difficulty.easy,
            )!
            .message,
        'Not released yet',
      );
    });
  });

  final sizes = <(String, double, double, double)>[
    ('phone 2x text', 360, 640, 2),
    ('tablet', 1024, 768, 1),
    ('portrait tablet', 768, 1024, 1),
    ('phone landscape', 640, 360, 1),
  ];
  for (final (name, width, height, scale) in sizes) {
    testWidgets('12 puzzles do not overflow: $name', (tester) async {
      await pumpPhone(
        tester,
        width: width,
        height: height,
        textScale: scale,
        puzzles: [
          for (var i = 0; i < 12; i++)
            FakeView(id: 'fake$i', icon: i.isEven ? 'sudoku' : 'takuzu'),
        ],
      );
      final list = find.byKey(const ValueKey('home-list'));
      await tester.drag(list, const Offset(0, -5000));
      await tester.pumpAndSettle();
      expect(tile('fake11').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      final first = tester.getTopLeft(tile('fake0')).dx;
      final second = tester.getTopLeft(tile('fake1')).dx;
      if (width >= 600) {
        expect(tester.getTopLeft(tile('fake10')).dx, first);
        await tester.drag(list, const Offset(0, 5000));
        await tester.pumpAndSettle();
        expect(
          tester.getTopLeft(tile('fake1')).dy,
          tester.getTopLeft(tile('fake0')).dy,
        );
        expect(tester.getTopLeft(tile('fake1')).dx, greaterThan(first));
      } else {
        expect(second, first);
      }
    });
  }
}
