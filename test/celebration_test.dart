import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/lights_out.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'pump.dart';

final _pop = find.byKey(const ValueKey('celebration'));

/// Solves the easy Lights Out of the day, without settling after the last press.
Future<void> _solve(WidgetTester tester) async {
  await pumpPhone(tester, prefs: {'seen|howto|lightsout': true});
  await openDifficulty(tester, 'lightsout');
  await tapAndSettle(tester, find.byKey(const ValueKey('difficulty-easy')));
  final daily = DailyPuzzle(const CalendarDate(2026, 12, 8), Difficulty.easy);
  final cells = cellsOf(minimalPresses(daily.puzzle.board)!).toList();
  for (final cell in cells) {
    final finder = find.byKey(ValueKey('cell-$cell'));
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pump();
  }
  expect(find.text('Solved!'), findsOneWidget);
}

double _scale(WidgetTester tester) =>
    tester.widget<ScaleTransition>(_pop).scale.value;

void main() {
  testWidgets('a fresh solve pops once; reopening does not', (tester) async {
    await _solve(tester);
    expect(_scale(tester), lessThan(1));
    await tester.pumpAndSettle();
    expect(_scale(tester), 1);

    // Turning the phone does not start it again.
    tester.view.physicalSize = const Size(640 * 3, 360 * 3);
    await tester.pump();
    expect(_scale(tester), 1);
    expect(tester.hasRunningAnimations, isFalse);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await openDifficulty(tester, 'lightsout');
    await tapAndSettle(tester, find.byKey(const ValueKey('difficulty-easy')));
    expect(find.text('Solved · read only'), findsOneWidget);
    expect(_pop, findsNothing);
  });

  testWidgets('no motion when animations are disabled', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await _solve(tester);
    expect(_pop, findsNothing);
    await tester.pumpAndSettle();
  });
}
