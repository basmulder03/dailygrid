import 'dart:io';

import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/lights_out.dart';
import 'package:dailygrid/core/lights_out_kind.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/data/app_model.dart';
import 'package:dailygrid/data/progress_store.dart';
import 'package:dailygrid/ui/app.dart';
import 'package:dailygrid/ui/lights_out_view.dart';
import 'package:dailygrid/ui/svg_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pump.dart';

Future<AppModel> pumpApp(
  WidgetTester tester,
  Clock clock, {
  Map<String, Object> extra = const {},
}) async {
  // A small phone, so layout overflows fail the test.
  tester.view.physicalSize = const Size(1080, 1920);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  // The first-open rules dialog is covered in how_to_test.dart.
  await tester.runAsync(() => SvgIcons.load(rootBundle));
  SharedPreferences.setMockInitialValues({
    'seen|howto|lightsout': true,
    ...extra,
  });
  final store = ProgressStore(await SharedPreferences.getInstance());
  final model = AppModel(store, clock: clock);
  await tester.pumpWidget(
    DailygridApp(model: model, puzzles: const [LightsOutView()]),
  );
  return model;
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('home to solved puzzle to scoreboard', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpApp(tester, () => DateTime(2026, 12, 8, 12));
    expect(find.text('Tuesday 8 December 2026'), findsWidgets);
    expect(find.bySemanticsLabel('Streak: 0 days'), findsOneWidget);
    expect(find.byKey(const ValueKey('day-2026-12-08')), findsOneWidget);
    expect(find.byKey(const ValueKey('day-2026-12-09')), findsNothing);
    // The first day is off the left end of the date strip.
    await tester.drag(
      find.byKey(const ValueKey('date-strip')),
      const Offset(500, 0),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('day-2026-12-01')), findsOneWidget);

    await openDifficulty(tester, 'lightsout');
    await tapVisible(tester, find.byKey(const ValueKey('difficulty-easy')));
    expect(find.text('Moves 0'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp(r'^Row 1, column 1, light (on|off)$')),
      findsOneWidget,
    );
    final daily = DailyPuzzle(const CalendarDate(2026, 12, 8), Difficulty.easy);
    for (final cell in cellsOf(minimalPresses(daily.puzzle.board)!)) {
      await tapVisible(tester, find.byKey(ValueKey('cell-$cell')));
    }

    expect(find.text('Solved!'), findsOneWidget);
    expect(find.text('Scoreboard'), findsOneWidget);
    expect(find.text('Simulated rival'), findsNWidgets(5));
    expect(find.text('You'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Lights Out, 1 of 3 solved'), findsOneWidget);
    expect(find.bySemanticsLabel('Streak: 1 day'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('leaving a game keeps it', (tester) async {
    final model = await pumpApp(
      tester,
      () => DateTime(2026, 12, 8, 12),
      extra: unlockedTo(lightsOutKind, Difficulty.hard, '2026-12-08'),
    );
    await openDifficulty(tester, 'lightsout');
    await tapVisible(tester, find.byKey(const ValueKey('difficulty-hard')));
    await tapVisible(tester, find.byKey(const ValueKey('cell-0')));
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(model.store.savedGame(model.today, Difficulty.hard)!.moves, 1);
    await openDifficulty(tester, 'lightsout');
    await tapVisible(tester, find.byKey(const ValueKey('difficulty-hard')));
    expect(find.text('Moves 1'), findsOneWidget);
  });

  testWidgets('the clock runs while inactive and stops when hidden', (
    tester,
  ) async {
    final model = await pumpApp(
      tester,
      () => DateTime(2026, 12, 8, 12),
      extra: unlockedTo(lightsOutKind, Difficulty.hard, '2026-12-08'),
    );
    await openDifficulty(tester, 'lightsout');
    await tapVisible(tester, find.byKey(const ValueKey('difficulty-hard')));
    int saved() =>
        model.store.savedGame(model.today, Difficulty.hard)!.elapsedMs;
    void change(AppLifecycleState state) =>
        tester.binding.handleAppLifecycleStateChanged(state);
    // The game's stopwatch runs on real time, so really wait.
    void wait() => sleep(const Duration(milliseconds: 300));

    change(AppLifecycleState.inactive);
    final atInactive = saved();
    wait();
    change(AppLifecycleState.hidden);
    final atHidden = saved();
    expect(atHidden - atInactive, greaterThanOrEqualTo(300));

    change(AppLifecycleState.paused);
    wait();
    change(AppLifecycleState.hidden);
    expect(saved() - atHidden, lessThan(300));

    // Visible again without focus: running again.
    change(AppLifecycleState.inactive);
    final visible = saved();
    wait();
    change(AppLifecycleState.hidden);
    expect(saved() - visible, greaterThanOrEqualTo(300));

    change(AppLifecycleState.inactive);
    change(AppLifecycleState.resumed);
  });

  testWidgets('rolls over at midnight and on resume', (tester) async {
    var now = DateTime(2026, 12, 8, 23, 59, 59);
    await pumpApp(tester, () => now);
    now = DateTime(2026, 12, 9);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Wednesday 9 December 2026'), findsWidgets);

    now = DateTime(2026, 12, 11, 8);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text('Friday 11 December 2026'), findsWidgets);
  });

  testWidgets('nothing is playable before launch', (tester) async {
    await pumpApp(tester, () => DateTime(2026, 11, 30));
    expect(find.textContaining('first puzzles arrive'), findsOneWidget);
    expect(find.byKey(const ValueKey('difficulty-easy')), findsNothing);
  });
}
