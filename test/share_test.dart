import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/lights_out.dart';
import 'package:dailygrid/core/mines_kind.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/data/app_model.dart';
import 'package:dailygrid/data/progress_store.dart';
import 'package:dailygrid/l10n/gen/app_localizations.dart';
import 'package:dailygrid/l10n/gen/app_localizations_en.dart';
import 'package:dailygrid/ui/lights_out_view.dart';
import 'package:dailygrid/ui/puzzle_names.dart';
import 'package:dailygrid/ui/puzzles.dart';
import 'package:dailygrid/ui/scoreboard.dart';
import 'package:dailygrid/ui/share_text.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pump.dart';

const _channel = MethodChannel('io.github.basmulder03.dailygrid/share');
const _day = CalendarDate(2026, 12, 8);
const _copied = 'Result copied to the clipboard';

/// The texts sent to the share channel; [error] makes it fail.
List<String> _mockShare(WidgetTester tester, {Exception? error}) {
  final shared = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, (
    call,
  ) async {
    expect(call.method, 'share');
    shared.add(call.arguments as String);
    if (error != null) throw error;
    return null;
  });
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      _channel,
      null,
    ),
  );
  return shared;
}

/// The texts put on the clipboard.
List<String> _mockClipboard(WidgetTester tester) {
  final copied = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add((call.arguments as Map)['text'] as String);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return copied;
}

const _stored = '{"moves":6,"elapsedMs":42000,"solvedOn":"2026-12-08"}';
const _storedText =
    'Dailygrid\nLights Out, Easy\nTuesday 8 December 2026\nTime 0:42\n6 moves';

Future<void> _openSolved(WidgetTester tester, {double textScale = 1}) async {
  await pumpPhone(
    tester,
    prefs: {
      'seen|howto|lightsout': true,
      'result|lightsout|$_day|easy': _stored,
    },
    puzzles: const [LightsOutView()],
    textScale: textScale,
  );
  await openDifficulty(tester, 'lightsout');
  await tapAndSettle(tester, find.byKey(const ValueKey('difficulty-easy')));
  expect(find.text('Solved · read only'), findsOneWidget);
}

void main() {
  setUpAll(initializeDateFormatting);

  group('text', () {
    test('Lights Out tells moves', () {
      expect(
        shareText(
          l10n: AppLocalizationsEn(),
          title: 'Lights Out',
          date: _day,
          difficulty: Difficulty.easy,
          result: const SolveResult(moves: 6, elapsedMs: 42000, solvedOn: _day),
        ),
        _storedText,
      );
    });

    test('others tell mistakes, hints and the rivals beaten', () {
      expect(
        shareText(
          l10n: AppLocalizationsEn(),
          title: 'Mines',
          date: _day,
          difficulty: Difficulty.hard,
          result: const SolveResult(
            moves: 40,
            elapsedMs: 3723000,
            solvedOn: _day,
            mistakes: 2,
            hints: 1,
            rivalsBeaten: 3,
            rivalCount: 5,
          ),
        ),
        'Dailygrid\nMines, Hard\nTuesday 8 December 2026\nTime 1:02:03\n'
        '2 mistakes, 1 hint\nBeat 3 of 5 simulated rivals',
      );
    });
  });

  test('every kind is covered, Mines included', () {
    expect(puzzleViews.map((v) => v.kind), contains(minesKind));
  });

  for (final view in puzzleViews) {
    final kind = view.kind;
    testWidgets('${kind.id}: the shared text does not depend on the board', (
      tester,
    ) async {
      final shared = _mockShare(tester);
      SharedPreferences.setMockInitialValues({});
      final model = AppModel(
        ProgressStore(await SharedPreferences.getInstance()),
      );
      final daily = Daily(kind, _day, Difficulty.hard);
      final other = Daily(kind, _day.addDays(1), Difficulty.hard).puzzle;
      final moves = kind.ranking == Ranking.movesThenTime;
      final result = SolveResult(
        moves: 14,
        elapsedMs: 300000,
        solvedOn: _day,
        mistakes: moves ? null : 0,
        hints: moves ? null : 2,
        rivalsBeaten: 4,
        rivalCount: 5,
      );
      // The real puzzle, then another board under the same date.
      for (final board in [
        daily,
        Daily(kind, _day, Difficulty.hard, generated: other),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: SingleChildScrollView(
                child: Scoreboard(model: model, daily: board, result: result),
              ),
            ),
          ),
        );
        await tapAndSettle(tester, find.text('Share'));
      }
      // Every character is accounted for, so none is left for the solution.
      final text =
          'Dailygrid\n${puzzleName(AppLocalizationsEn(), kind)}, Hard\nTuesday 8 December 2026\n'
          'Time 5:00\n${moves ? '14 moves' : '0 mistakes, 2 hints'}\n'
          'Beat 4 of 5 simulated rivals';
      expect(shared, [text, text]);
    });
  }

  testWidgets('a solved puzzle shares through the channel', (tester) async {
    final shared = _mockShare(tester);
    final copied = _mockClipboard(tester);
    await _openSolved(tester);
    await tapAndSettle(tester, find.text('Share'));
    expect(shared, [_storedText]);
    expect(copied, isEmpty);
    expect(find.text(_copied), findsNothing);
  });

  testWidgets('after a replay it still shares the first result', (
    tester,
  ) async {
    final shared = _mockShare(tester);
    await pumpPhone(
      tester,
      prefs: {'seen|howto|lightsout': true},
      puzzles: const [LightsOutView()],
    );
    await openDifficulty(tester, 'lightsout');
    await tapAndSettle(tester, find.byKey(const ValueKey('difficulty-easy')));
    final cells = cellsOf(
      minimalPresses(DailyPuzzle(_day, Difficulty.easy).puzzle.board)!,
    );
    Future<void> press(Iterable<int> presses) async {
      for (final cell in presses) {
        await tapAndSettle(tester, find.byKey(ValueKey('cell-$cell')));
      }
    }

    await press(cells);
    expect(find.text('Solved!'), findsOneWidget);
    await tapAndSettle(tester, find.text('Share'));
    await tapAndSettle(tester, find.text('Play again'));
    // Two presses that cancel out make the replay longer.
    await press([0, 0, ...cells]);
    expect(find.textContaining('This replay'), findsOneWidget);
    await tapAndSettle(tester, find.text('Share'));
    expect(shared, hasLength(2));
    expect(shared.first, contains('\n${cells.length} moves'));
    expect(shared.last, shared.first);
  });

  testWidgets('copies when there is no share plugin', (tester) async {
    // Thrown by a mock handler, this answers as a missing plugin does.
    _mockShare(tester, error: MissingPluginException());
    final copied = _mockClipboard(tester);
    await _openSolved(tester);
    await tapAndSettle(tester, find.text('Share'));
    expect(copied, [_storedText]);
    expect(find.text(_copied), findsOneWidget);
  });

  testWidgets('copies when sharing fails', (tester) async {
    _mockShare(tester, error: PlatformException(code: 'error'));
    final copied = _mockClipboard(tester);
    await _openSolved(tester);
    await tapAndSettle(tester, find.text('Share'));
    expect(copied, [_storedText]);
    expect(find.text(_copied), findsOneWidget);
  });

  testWidgets('copies without asking the channel off Android', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      final shared = _mockShare(tester);
      final copied = _mockClipboard(tester);
      await _openSolved(tester);
      await tapAndSettle(tester, find.text('Share'));
      expect(shared, isEmpty);
      expect(copied, [_storedText]);
      expect(find.text(_copied), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('fits at 360 dp with 2x text', (tester) async {
    _mockShare(tester, error: MissingPluginException());
    _mockClipboard(tester);
    await _openSolved(tester, textScale: 2);
    await tapAndSettle(tester, find.text('Share'));
    expect(find.text(_copied), findsOneWidget);
    // An overflow would have failed the test by now.
    expect(tester.takeException(), isNull);
  });
}
