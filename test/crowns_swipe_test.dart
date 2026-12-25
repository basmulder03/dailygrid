import 'package:dailygrid/core/crowns_kind.dart';
import 'package:dailygrid/core/grid.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/data/app_model.dart';
import 'package:dailygrid/ui/crowns_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'pump.dart';

final _puzzle = Daily(crownsKind, crownsReleaseDate, Difficulty.easy).puzzle;

Finder _cell(int i) => find.byKey(ValueKey('cell-$i'));

Future<Object?> _generate(
  Object? kind,
  Object? date,
  Object? difficulty,
) async => _puzzle;

/// The easy board on a screen so small that the page scrolls.
Future<AppModel> _open(WidgetTester tester) async {
  final model = await pumpPhone(
    tester,
    height: 480,
    prefs: {'seen|howto|crowns': true},
    clock: () => DateTime(2026, 12, 12, 12),
    puzzles: const [CrownsView()],
    generate: _generate,
  );
  await openDifficulty(tester, 'crowns');
  await tapAndSettle(tester, find.byKey(const ValueKey('difficulty-easy')));
  return model;
}

/// One fast move from the middle of cell [from] to that of cell [to].
Future<void> _swipe(WidgetTester tester, int from, int to) async {
  final start = tester.getCenter(_cell(from));
  await tester.dragFrom(start, tester.getCenter(_cell(to)) - start);
  await tester.pump();
}

/// What the screen reader says about the cells of the top row.
List<String> _row(WidgetTester tester) => [
  for (var i = 0; i < 6; i++)
    switch (tester.getSemantics(_cell(i)).label) {
      final label when label.contains('no crown') => 'x',
      final label when label.contains('empty') => '.',
      _ => 'C',
    },
];

double _scrolled(WidgetTester tester) => tester
    .state<ScrollableState>(find.byType(Scrollable).first)
    .position
    .pixels;

Future<void> _undo(WidgetTester tester) async {
  await tester.ensureVisible(find.byTooltip('Undo'));
  await tester.tap(find.byTooltip('Undo'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(_cell(0));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a swipe paints or erases crosses, leaves crowns, is one step', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final model = await _open(tester);
    int moves() => model.store
        .savedGame(
          crownsReleaseDate.addDays(11),
          Difficulty.easy,
          kind: crownsKind,
        )!
        .moves;
    // A tap still cycles at once: cross, then crown.
    await tester.tap(_cell(2));
    await tester.pump();
    expect(_row(tester).join(), '..x...');
    await tester.tap(_cell(2));
    await tester.pump();
    expect(_row(tester).join(), '..C...');

    await _swipe(tester, 0, 5);
    expect(_row(tester).join(), 'xxCxxx');
    // Starting on the crown does nothing.
    await _swipe(tester, 2, 5);
    expect(_row(tester).join(), 'xxCxxx');
    // Starting on a cross erases, and only crosses.
    await _swipe(tester, 4, 0);
    expect(_row(tester).join(), '..C..x');
    // Two taps and two swipes; the one from the crown changed nothing.
    expect(moves(), 4);

    await _undo(tester);
    expect(_row(tester).join(), 'xxCxxx');
    await _undo(tester);
    expect(_row(tester).join(), '..C...');
    semantics.dispose();
  });

  testWidgets('a swipe does not scroll the page, which scrolls elsewhere', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _open(tester);
    final before = _scrolled(tester);
    await _swipe(tester, 18, 0);
    await _swipe(tester, 1, 19);
    expect(_scrolled(tester), before);
    expect(tester.getSemantics(_cell(6)).label, contains('no crown'));

    await tester.dragFrom(const Offset(8, 300), const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(_scrolled(tester), greaterThan(before));
    semantics.dispose();
  });

  testWidgets('a cancelled swipe is one step', (tester) async {
    final semantics = tester.ensureSemantics();
    await _open(tester);
    final gesture = await tester.startGesture(tester.getCenter(_cell(0)));
    await gesture.moveTo(tester.getCenter(_cell(3)));
    await gesture.cancel();
    await tester.pump();
    expect(_row(tester).join(), 'xxxx..');
    await _undo(tester);
    expect(_row(tester).join(), '......');
    semantics.dispose();
  });

  test('a swipe survives saving, and a hint in its first cell', () {
    final rules = CrownsRules(_puzzle);
    final cell = _puzzle.solution.indexOf(1);
    final other = _puzzle.solution.indexOf(0);
    expect(rules.apply(GridMove.cross(cell, 1)), MoveResult.applied);
    expect(
      rules.apply(GridMove.cross(other, 1, join: true)),
      MoveResult.continued,
    );
    CrownsRules reloaded() {
      final saved = rules.encode();
      return CrownsRules(_puzzle)
        ..restore(crownsKind.decodeBoard(saved.board, saved.history));
    }

    final again = reloaded();
    expect(again.undo(), isTrue);
    expect(again.notes, everyElement(0));
    expect(again.canUndo, isFalse);

    // As a hint does once the cross is off the cell.
    rules.apply(GridMove.cross(cell, 0));
    expect(rules.apply(GridMove.fill(cell, 1)), MoveResult.applied);
    final hinted = reloaded();
    expect(hinted.undo(), isTrue);
    expect(hinted.cells[cell], 1);
    expect(hinted.notes, everyElement(0));
    expect(hinted.canUndo, isFalse);
  });
}
