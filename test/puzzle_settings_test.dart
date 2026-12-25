import 'package:dailygrid/core/bridges_kind.dart';
import 'package:dailygrid/core/crowns_kind.dart';
import 'package:dailygrid/core/lights_out_kind.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/sudoku_kind.dart';
import 'package:dailygrid/data/app_model.dart';
import 'package:dailygrid/core/takuzu_kind.dart';
import 'package:dailygrid/data/progress_store.dart';
import 'package:dailygrid/l10n/gen/app_localizations.dart';
import 'package:dailygrid/ui/bridges_view.dart';
import 'package:dailygrid/ui/crowns_view.dart';
import 'package:dailygrid/ui/lights_out_view.dart';
import 'package:dailygrid/ui/puzzle_view.dart';
import 'package:dailygrid/ui/sudoku_view.dart';
import 'package:dailygrid/ui/takuzu_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_puzzle.dart';
import 'pump.dart';

final _easy = find.byKey(const ValueKey('difficulty-easy'));
const _seen = {
  'seen|howto|bridges': true,
  'seen|howto|crowns': true,
  'seen|howto|fake': true,
  'seen|howto|lightsout': true,
  'seen|howto|sudoku': true,
  'seen|howto|takuzu': true,
};
final _settings = find.byTooltip('Puzzle settings');

/// Opens today's easy Sudoku, waiting for the real isolate that makes it.
Future<void> _openSudoku(
  WidgetTester tester,
  AppModel model, {
  PuzzleKind<Object?, Object?> kind = sudokuKind,
}) async {
  await openDifficulty(tester, kind.id);
  await tester.ensureVisible(_easy);
  await tester.pumpAndSettle();
  await tester.tap(_easy);
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  for (var i = 0; i < 2000; i++) {
    if (model.dailies.ready(kind, model.today, Difficulty.easy) != null) {
      break;
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the sheet lists exactly the declared helpers', (tester) async {
    final model = await pumpPhone(
      tester,
      prefs: _seen,
      puzzles: const [SudokuView()],
    );
    await _openSudoku(tester, model);
    await tapAndSettle(tester, _settings);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.byType(SwitchListTile), findsNWidgets(5));
    for (final helper in const SudokuView().helpers) {
      expect(
        find.text(helper.title(lookupAppLocalizations(const Locale('en')))),
        findsOneWidget,
      );
      expect(
        find.text(
          helper.description(lookupAppLocalizations(const Locale('en'))),
        ),
        findsOneWidget,
      );
    }
  });

  testWidgets('Crowns lists its one helper, on, and the switch is stored', (
    tester,
  ) async {
    final model = await pumpPhone(
      tester,
      prefs: _seen,
      clock: () => DateTime(2026, 12, 12, 12),
      puzzles: const [CrownsView()],
    );
    await _openSudoku(tester, model, kind: crownsKind);
    await tapAndSettle(tester, _settings);
    expect(find.byType(SwitchListTile), findsNWidgets(1));
    for (final helper in const CrownsView().helpers) {
      expect(
        find.text(helper.title(lookupAppLocalizations(const Locale('en')))),
        findsOneWidget,
      );
      expect(
        find.text(
          helper.description(lookupAppLocalizations(const Locale('en'))),
        ),
        findsOneWidget,
      );
    }
    final tile = find.widgetWithText(
      SwitchListTile,
      'Cross out cells a crown rules out',
    );
    expect(tester.widget<SwitchListTile>(tile).value, isTrue);
    await tapAndSettle(tester, tile);
    expect(tester.widget<SwitchListTile>(tile).value, isFalse);
    expect(model.helperOn(crownsKind, 'auto_cross', defaultOn: true), isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('setting|helper|crowns|auto_cross'), isFalse);
  });

  testWidgets('Bridges lists its one helper, on, and the switch is stored', (
    tester,
  ) async {
    final model = await pumpPhone(
      tester,
      prefs: _seen,
      clock: () => DateTime(2026, 12, 12, 12),
      puzzles: const [BridgesView()],
    );
    await _openSudoku(tester, model, kind: bridgesKind);
    await tapAndSettle(tester, _settings);
    expect(find.byType(SwitchListTile), findsNWidgets(1));
    final tile = find.widgetWithText(SwitchListTile, 'Dim finished islands');
    expect(tester.widget<SwitchListTile>(tile).value, isTrue);
    await tapAndSettle(tester, tile);
    expect(
      model.helperOn(bridgesKind, 'complete_islands', defaultOn: true),
      isFalse,
    );
  });

  testWidgets('a toggle updates the board, the settings and storage', (
    tester,
  ) async {
    final model = await pumpPhone(
      tester,
      prefs: _seen,
      puzzles: const [FakeHelperView()],
      width: 320,
    );
    await openDifficulty(tester, 'fake');
    await tapAndSettle(tester, _easy);
    expect(find.text('helper on'), findsOneWidget);
    await tapAndSettle(tester, _settings);
    final tile = find.widgetWithText(SwitchListTile, 'Shout');
    await tapAndSettle(tester, tile);
    expect(tester.widget<SwitchListTile>(tile).value, isFalse);
    // The board behind the sheet follows.
    expect(find.text('helper off'), findsOneWidget);
    expect(model.helperOn(const FakeKind(), 'shout', defaultOn: true), isFalse);

    // Stored: a new model over the same preferences sees it.
    final again = AppModel(
      ProgressStore(await SharedPreferences.getInstance()),
    );
    expect(again.helperOn(const FakeKind(), 'shout', defaultOn: true), isFalse);
  });

  testWidgets('the Settings screen shows the choice', (tester) async {
    final model = await pumpPhone(
      tester,
      prefs: _seen,
      puzzles: const [SudokuView()],
    );
    await _openSudoku(tester, model);
    await tapAndSettle(tester, _settings);
    final peers = find.widgetWithText(
      SwitchListTile,
      'Highlight row, column and box',
    );
    await tapAndSettle(tester, peers);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tapAndSettle(tester, find.byTooltip('Settings'));
    expect(tester.widget<SwitchListTile>(peers).value, isFalse);
  });

  testWidgets('the clock stands still while the sheet is open', (tester) async {
    final model = await pumpPhone(
      tester,
      prefs: _seen,
      puzzles: const [FakeHelperView()],
      stopwatch: tester.binding.clock.stopwatch,
    );
    int? saved() => model.store
        .savedGame(model.today, Difficulty.easy, kind: const FakeKind())
        ?.elapsedMs;
    void change(AppLifecycleState state) =>
        tester.binding.handleAppLifecycleStateChanged(state);
    // Saves the time by hiding the app, then comes back.
    int? snapshot() {
      change(AppLifecycleState.inactive);
      final value = saved();
      change(AppLifecycleState.resumed);
      return value;
    }

    await openDifficulty(tester, 'fake');
    await tapAndSettle(tester, _easy);
    await tester.pump(const Duration(seconds: 1));
    await tapAndSettle(tester, _settings);
    final open = snapshot();
    expect(open, isNotNull);
    await tester.pump(const Duration(seconds: 5));
    expect(snapshot(), open);

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    final closed = snapshot()!;
    await tester.pump(const Duration(seconds: 2));
    expect(snapshot()! - closed, 2000);
  });

  testWidgets('no button without helpers', (tester) async {
    await pumpPhone(tester, prefs: _seen, puzzles: const [FakeView()]);
    await openDifficulty(tester, 'fake');
    await tapAndSettle(tester, _easy);
    expect(find.byTooltip('How to play'), findsOneWidget);
    expect(_settings, findsNothing);
  });

  testWidgets('no button for Lights Out', (tester) async {
    await pumpPhone(tester, puzzles: const [LightsOutView()]);
    await openDifficulty(tester, 'lightsout');
    await tapAndSettle(tester, _easy);
    await tapAndSettle(tester, find.text('Got it'));
    expect(_settings, findsNothing);
  });

  testWidgets('a wide screen opens a dialog', (tester) async {
    final model = await pumpPhone(
      tester,
      prefs: _seen,
      puzzles: const [SudokuView()],
      width: 800,
    );
    await _openSudoku(tester, model);
    await tapAndSettle(tester, _settings);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byType(SwitchListTile), findsNWidgets(5));
    await tapAndSettle(tester, find.text('Done'));
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('it scrolls at 2x text in the dark', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final model = await pumpPhone(
      tester,
      prefs: _seen,
      puzzles: const [SudokuView()],
    );
    await _openSudoku(tester, model);
    await tapAndSettle(tester, _settings);
    expect(tester.takeException(), isNull);
    await tester.drag(
      find.byType(SingleChildScrollView).last,
      const Offset(0, -400),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  for (final dark in [false, true]) {
    for (final puzzle in <(String, PuzzleView<Object?, Object?>, PuzzleKind)>[
      ('Sudoku', const SudokuView(), sudokuKind),
      ('Takuzu', const TakuzuView(), takuzuKind),
      ('Crowns', const CrownsView(), crownsKind),
      // The game screen's own row, for boards that do not host the actions.
      ('Lights Out', const LightsOutView(), lightsOutKind),
      ('Fake with helper', const FakeHelperView(), const FakeKind()),
    ]) {
      final tips = [
        if (puzzle.$2 is SudokuView ||
            puzzle.$2 is TakuzuView ||
            puzzle.$2 is CrownsView)
          'Hint',
        'Undo',
        'Restart',
        if (puzzle.$2.helpers.isNotEmpty) 'Puzzle settings',
      ];
      testWidgets('${puzzle.$1} action row stays on one line at 2x text '
          '${dark ? 'dark' : 'light'}', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        tester.platformDispatcher.platformBrightnessTestValue = dark
            ? Brightness.dark
            : Brightness.light;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        final model = await pumpPhone(
          tester,
          prefs: _seen,
          puzzles: [puzzle.$2],
          // After the release of Crowns, so that every kind is playable.
          clock: () => DateTime(2026, 12, 12, 12),
        );
        await _openSudoku(tester, model, kind: puzzle.$3);
        final buttons = [for (final tip in tips) find.byTooltip(tip)];
        await tester.ensureVisible(buttons.last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final ys = [for (final b in buttons) tester.getCenter(b).dy];
        expect(ys.toSet().length, 1, reason: '$ys');
        for (final b in buttons) {
          final box = tester.getRect(b);
          expect(box.left, greaterThanOrEqualTo(0));
          expect(box.right, lessThanOrEqualTo(360));
        }
        expect(
          find.descendant(
            of: find.byType(AppBar),
            matching: find.byTooltip('Puzzle settings'),
          ),
          findsNothing,
        );
      });
    }
  }
}
