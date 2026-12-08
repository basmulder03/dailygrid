import 'dart:io';

import 'package:dailygrid/core/lights_out_kind.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/ui/lights_out_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'pump.dart';

void main() {
  final title = find.text('How to play Lights Out');
  final easy = find.byKey(const ValueKey('difficulty-easy'));

  testWidgets('rules open the first time only, and from the help button', (
    tester,
  ) async {
    final model = await pumpPhone(
      tester,
      width: 320,
      puzzles: const [LightsOutView()],
    );
    await tapAndSettle(tester, easy);
    expect(title, findsOneWidget);
    expect(find.text('Goal: turn every light off.'), findsOneWidget);
    expect(find.text('Tap the middle light'), findsOneWidget);
    await tapAndSettle(tester, find.text('Got it'));
    expect(title, findsNothing);
    expect(model.store.howToSeen(lightsOutKind), isTrue);

    await tapAndSettle(tester, find.byTooltip('How to play'));
    expect(title, findsOneWidget);
    await tapAndSettle(tester, find.text('Got it'));

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tapAndSettle(tester, find.byKey(const ValueKey('difficulty-medium')));
    expect(title, findsNothing);
  });

  testWidgets('the clock stands still while the rules are open', (
    tester,
  ) async {
    final model = await pumpPhone(tester, puzzles: const [LightsOutView()]);
    int? saved() =>
        model.store.savedGame(model.today, Difficulty.easy)?.elapsedMs;
    void change(AppLifecycleState state) =>
        tester.binding.handleAppLifecycleStateChanged(state);
    // The game's stopwatch runs on real time, so really wait.
    void wait() => sleep(const Duration(milliseconds: 300));
    // Waits, loses and regains focus, waits again, then saves by hiding.
    void awayAndBack() {
      wait();
      change(AppLifecycleState.inactive);
      change(AppLifecycleState.resumed);
      wait();
      change(AppLifecycleState.inactive);
      change(AppLifecycleState.hidden);
      change(AppLifecycleState.inactive);
      change(AppLifecycleState.resumed);
    }

    await tapAndSettle(tester, easy);
    awayAndBack();
    // No time at all, so there is nothing to save.
    expect(saved(), isNull);
    // The clock runs from here to the help button, so draw as few frames as
    // possible: each one takes real time.
    Future<void> quickTap(Finder finder) async {
      await tester.tap(finder);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    await quickTap(find.text('Got it'));
    await quickTap(find.byKey(const ValueKey('cell-0')));
    await quickTap(find.byTooltip('How to play'));
    expect(title, findsOneWidget);
    final opened = saved()!;
    expect(opened, lessThan(300));
    awayAndBack();
    expect(saved(), opened);

    // Closed: running again.
    await tapAndSettle(tester, find.text('Got it'));
    wait();
    change(AppLifecycleState.inactive);
    expect(saved()! - opened, greaterThanOrEqualTo(300));
    change(AppLifecycleState.resumed);
  });
}
