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

  for (final brightness in Brightness.values) {
    testWidgets('each home tile carries its accent, ${brightness.name}', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await pumpPhone(tester, clock: () => DateTime(2026, 12, 20, 12));
      final light = brightness == Brightness.light;
      final accents = {
        'sudoku': light ? 0xFFFFD466 : 0xFFFFD166,
        'takuzu': light ? 0xFFA8DDB5 : 0xFF7EE0B0,
        'crowns': light ? 0xFFFFB3A1 : 0xFFFF8FA3,
        'mines': light ? 0xFFC9C2FF : 0xFFC3B1FF,
        'bridges': light ? 0xFFA5D8F3 : 0xFF8FD3FF,
        'lightsout': light ? 0xFFFFC6DD : 0xFFFFB784,
      };
      for (final MapEntry(key: id, value: accent) in accents.entries) {
        final strip = tester.widget<Container>(
          find.byKey(ValueKey('tile-accent-$id')),
        );
        final border =
            (strip.decoration! as BoxDecoration).border! as BorderDirectional;
        expect(border.start.color, Color(accent), reason: id);
      }
    });
  }

  testWidgets('the board card leaves the board its full width', (tester) async {
    await pumpPhone(
      tester,
      prefs: {'seen|howto|lightsout': true},
      puzzles: const [LightsOutView()],
    );
    await openDifficulty(tester, 'lightsout');
    await tapAndSettle(tester, find.byKey(const ValueKey('difficulty-easy')));
    expect(tester.getSize(find.byType(GridView)).width, 328);
    final card = tester.getRect(find.byKey(const ValueKey('board-card')));
    expect((card.left, card.right), (8, 352));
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
