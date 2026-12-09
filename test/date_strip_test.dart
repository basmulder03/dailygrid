import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/ui/crowns_view.dart';
import 'package:dailygrid/ui/lights_out_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_puzzle.dart';
import 'pump.dart';

Finder day(String date) => find.byKey(ValueKey('day-$date'));
final strip = find.byKey(const ValueKey('date-strip'));

String solve(String date) => '{"moves":5,"elapsedMs":1000,"solvedOn":"$date"}';

/// Every difficulty on 7 December and one on 6 December.
final solved = <String, Object>{
  for (final difficulty in ['easy', 'medium', 'hard'])
    'result|lightsout|2026-12-07|$difficulty': solve('2026-12-07'),
  'result|lightsout|2026-12-06|easy': solve('2026-12-06'),
};

Finder icon(String date, IconData data) =>
    find.descendant(of: day(date), matching: find.byIcon(data));

void main() {
  testWidgets('runs from launch to today, above the rest, opening at today', (
    tester,
  ) async {
    var now = DateTime(2027, 3, 1, 12);
    final model = await pumpPhone(tester, width: 320, clock: () => now);
    expect(day('2027-03-01').hitTestable(), findsOneWidget);
    expect(day('2027-03-02'), findsNothing);
    expect(day('2026-12-01'), findsNothing);
    expect(
      tester.getBottomLeft(strip).dy,
      lessThanOrEqualTo(
        tester.getTopLeft(find.byKey(const ValueKey('tile-lightsout'))).dy,
      ),
    );

    await tester.scrollUntilVisible(
      day('2026-12-01'),
      500,
      scrollable: find.descendant(of: strip, matching: find.byType(Scrollable)),
      maxScrolls: 100,
    );
    await tester.drag(strip, const Offset(2000, 0));
    await tester.pumpAndSettle();
    expect(day('2026-12-01').hitTestable(), findsOneWidget);
    expect(
      find.byKey(const ValueKey('day-2026-11-30'), skipOffstage: false),
      findsNothing,
    );

    now = DateTime(2027, 3, 2, 12);
    model.refreshDay();
    await tester.drag(strip, const Offset(-20000, 0));
    await tester.pumpAndSettle();
    expect(day('2027-03-02').hitTestable(), findsOneWidget);
  });

  testWidgets('marks today, the selection and completion, and selects', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final model = await pumpPhone(
      tester,
      width: 320,
      prefs: solved,
      puzzles: const [LightsOutView()],
    );
    expect(
      tester.getSemantics(day('2026-12-08')),
      isSemantics(
        label: 'Tuesday 8 December 2026, today',
        isSelected: true,
        isButton: true,
      ),
    );
    expect(icon('2026-12-07', Icons.check_circle), findsOneWidget);
    expect(icon('2026-12-06', Icons.timelapse), findsOneWidget);
    expect(icon('2026-12-05', Icons.check_circle), findsNothing);
    expect(icon('2026-12-05', Icons.timelapse), findsNothing);
    expect(
      find.bySemanticsLabel('Monday 7 December 2026, all solved'),
      findsOneWidget,
    );

    await tester.tap(day('2026-12-06'));
    await tester.pumpAndSettle();
    expect(model.selected.toString(), '2026-12-06');
    expect(find.text('Sunday 6 December 2026'), findsOneWidget);
    expect(
      tester.getSemantics(day('2026-12-06')),
      isSemantics(
        label: 'Sunday 6 December 2026, partly solved',
        isSelected: true,
      ),
    );
    expect(
      tester.getSemantics(day('2026-12-08')),
      isSemantics(isSelected: false),
    );
    semantics.dispose();
  });

  testWidgets('a day is only complete when every puzzle is', (tester) async {
    await pumpPhone(
      tester,
      prefs: solved,
      puzzles: const [LightsOutView(), FakeView()],
    );
    expect(icon('2026-12-07', Icons.timelapse), findsOneWidget);
    expect(icon('2026-12-07', Icons.check_circle), findsNothing);
  });

  testWidgets('a day before Crowns does not wait for Crowns to be complete', (
    tester,
  ) async {
    await pumpPhone(
      tester,
      clock: () => DateTime(2026, 12, 12, 12),
      prefs: {
        for (final date in ['2026-12-09', '2026-12-10'])
          for (final difficulty in ['easy', 'medium', 'hard'])
            'result|lightsout|$date|$difficulty': solve(date),
      },
      puzzles: const [LightsOutView(), CrownsView()],
    );
    expect(crownsReleaseDate.toString(), '2026-12-10');
    // The day before the release has no Crowns: Lights Out alone completes it.
    expect(icon('2026-12-09', Icons.check_circle), findsOneWidget);
    // On the release day Crowns is part of the day.
    expect(icon('2026-12-10', Icons.timelapse), findsOneWidget);
    expect(icon('2026-12-10', Icons.check_circle), findsNothing);
  });

  testWidgets('fits large text on a narrow phone', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpPhone(tester, width: 320, prefs: solved);
    expect(day('2026-12-08').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
