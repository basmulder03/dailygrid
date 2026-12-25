import 'package:dailygrid/core/calendar_date.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_puzzle.dart';
import 'pump.dart';

// The one V1 rival of the fake puzzle takes 70 s, so an instant solve wins.
const _final = 'You beat 1 of 1 rival';
const _start = 'You beat 0 of 1 rival';
const _sentence = '3 of 3 stars. You beat 1 of 1 rival.';

/// Solves today's fake puzzle, without settling after the last press.
Future<void> _solve(
  WidgetTester tester, {
  double textScale = 1,
  CalendarDate? castFrom,
}) async {
  await pumpPhone(
    tester,
    prefs: {'seen|howto|fake': true},
    puzzles: const [FakeView()],
    textScale: textScale,
    castFrom: castFrom ?? const CalendarDate(9999, 1, 1),
  );
  await openDifficulty(tester, 'fake');
  await tapAndSettle(tester, find.byKey(const ValueKey('difficulty-easy')));
  await tester.ensureVisible(find.text('finish'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('finish'));
  await tester.pump();
}

double _lastStar(WidgetTester tester) => tester
    .widget<Transform>(find.byKey(const ValueKey('star-2')))
    .transform
    .entry(0, 0);

void _expectFinal(WidgetTester tester) {
  expect(_lastStar(tester), 1);
  expect(find.text(_final), findsOneWidget);
  expect(find.text(_start), findsNothing);
}

void main() {
  testWidgets('a fresh solve counts up without moving the rest', (
    tester,
  ) async {
    await _solve(tester);
    expect(_lastStar(tester), 0);
    expect(find.text(_start), findsOneWidget);
    final below = tester.getTopLeft(find.text('Scoreboard'));

    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.getTopLeft(find.text('Scoreboard')), below);
    await tester.pumpAndSettle();
    _expectFinal(tester);
    expect(tester.getTopLeft(find.text('Scoreboard')), below);

    // Neither turning the phone nor scrolling away and back starts it again.
    tester.view.physicalSize = const Size(640 * 3, 360 * 3);
    await tester.pump();
    await tester.ensureVisible(find.text('Play again'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(_final));
    await tester.pump();
    _expectFinal(tester);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('no replay of the stored result or on reopening', (tester) async {
    await _solve(tester);
    await tester.pumpAndSettle();

    await tapAndSettle(tester, find.text('Play again'));
    await tester.ensureVisible(find.text('finish'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('finish'));
    await tester.pump();
    _expectFinal(tester);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await openDifficulty(tester, 'fake');
    await tester.ensureVisible(find.byKey(const ValueKey('difficulty-easy')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('difficulty-easy')));
    // The first frame that has the reveal, while the route still slides in.
    await tester.pump();
    await tester.pump();
    _expectFinal(tester);
  });

  testWidgets('the final state at once with animations disabled', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await _solve(tester);
    _expectFinal(tester);
    await tester.pumpAndSettle();
  });

  testWidgets('one live sentence with the final values from the start', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _solve(tester);
    expect(
      tester.getSemantics(find.bySemanticsLabel(_sentence)),
      isSemantics(label: _sentence, isLiveRegion: true),
    );
    expect(find.bySemanticsLabel(_start), findsNothing);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(_final), findsNothing);
    semantics.dispose();
  });

  testWidgets('fits 360dp at twice the text size with 12 cast rivals', (
    tester,
  ) async {
    await _solve(
      tester,
      textScale: 2,
      castFrom: const CalendarDate(2026, 12, 1),
    );
    final below = tester.getTopLeft(find.text('Scoreboard'));
    await tester.pumpAndSettle();
    expect(find.textContaining(RegExp(r'You beat \d+ of 12')), findsOneWidget);
    expect(tester.getTopLeft(find.text('Scoreboard')), below);
    expect(tester.takeException(), isNull);
  });
}
