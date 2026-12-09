import 'package:dailygrid/core/lights_out_kind.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/core/crowns_kind.dart';
import 'package:dailygrid/ui/crowns_view.dart';
import 'package:dailygrid/ui/lights_out_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'pump.dart';

void main() {
  final title = find.text('How to play Lights Out');
  final easy = find.byKey(const ValueKey('difficulty-easy'));
  final medium = find.byKey(const ValueKey('difficulty-medium'));

  testWidgets('rules open the first time only, and from the help button', (
    tester,
  ) async {
    final model = await pumpPhone(
      tester,
      width: 320,
      puzzles: const [LightsOutView()],
      prefs: unlockedTo(lightsOutKind, Difficulty.medium, '2026-12-08'),
    );
    // Easy is a stored result here, which opens read-only: use medium.
    await openDifficulty(tester, 'lightsout');
    await tapAndSettle(tester, medium);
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
    await openDifficulty(tester, 'lightsout');
    await tapAndSettle(tester, medium);
    expect(title, findsNothing);
    expect(find.text('Moves 0'), findsOneWidget);
  });

  testWidgets('Crowns shows its rules and a picture the first time', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final model = await pumpPhone(
      tester,
      width: 320,
      textScale: 2,
      clock: () => DateTime(2026, 12, 12, 12),
      puzzles: const [CrownsView()],
      generate: (kind, date, difficulty) async =>
          Daily(kind, date, difficulty).puzzle,
    );
    await openDifficulty(tester, 'crowns');
    await tapAndSettle(tester, easy);
    expect(find.text('How to play Crowns'), findsOneWidget);
    expect(
      find.textContaining('one crown in every row, every column and every'),
      findsOneWidget,
    );
    expect(find.text('Where can the next crown not go?'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('Example: a crown in the middle')),
      findsOneWidget,
    );
    expect(find.textContaining('per mistake'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tapAndSettle(tester, find.text('Got it'));
    expect(model.store.howToSeen(crownsKind), isTrue);
    semantics.dispose();
  });

  testWidgets('the clock stands still while the rules are open', (
    tester,
  ) async {
    final model = await pumpPhone(
      tester,
      puzzles: const [LightsOutView()],
      // Runs on the test's fake time, which only pumping moves.
      stopwatch: tester.binding.clock.stopwatch,
    );
    int? saved() =>
        model.store.savedGame(model.today, Difficulty.easy)?.elapsedMs;
    void change(AppLifecycleState state) =>
        tester.binding.handleAppLifecycleStateChanged(state);
    Future<void> wait() => tester.pump(const Duration(milliseconds: 300));
    // Waits, loses and regains focus, waits again, then saves by hiding.
    Future<void> awayAndBack() async {
      await wait();
      change(AppLifecycleState.inactive);
      change(AppLifecycleState.resumed);
      await wait();
      change(AppLifecycleState.inactive);
      change(AppLifecycleState.hidden);
      change(AppLifecycleState.inactive);
      change(AppLifecycleState.resumed);
    }

    await openDifficulty(tester, 'lightsout');
    await tapAndSettle(tester, easy);
    await awayAndBack();
    // No time at all, so there is nothing to save.
    expect(saved(), isNull);
    // Moves the clock by exactly one second, if it is running.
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
    // One second after closing the rules, one after the press.
    expect(opened, 2000);
    await awayAndBack();
    expect(saved(), opened);

    // Closed: running again.
    await quickTap(find.text('Got it'));
    await wait();
    change(AppLifecycleState.inactive);
    expect(saved(), opened + 1300);
    change(AppLifecycleState.resumed);
  });

  testWidgets('help activated twice opens one dialog', (tester) async {
    await pumpPhone(tester, puzzles: const [LightsOutView()]);
    await openDifficulty(tester, 'lightsout');
    await tapAndSettle(tester, easy);
    await tapAndSettle(tester, find.text('Got it'));
    // Called directly: the navigator swallows a second pointer tap, but not a
    // second activation that does not come from a pointer.
    final help = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.help_outline),
    );
    help.onPressed!();
    help.onPressed!();
    await tester.pumpAndSettle();
    expect(title, findsOneWidget);
    await tapAndSettle(tester, find.text('Got it'));
    expect(title, findsNothing);

    // The guard is lifted again.
    await tapAndSettle(tester, find.byTooltip('How to play'));
    expect(title, findsOneWidget);
  });
}
