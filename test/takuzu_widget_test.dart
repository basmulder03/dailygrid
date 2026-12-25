import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/core/sudoku_kind.dart';
import 'package:dailygrid/core/takuzu_explain.dart';
import 'package:dailygrid/core/takuzu_kind.dart';
import 'package:dailygrid/data/app_model.dart';
import 'package:dailygrid/data/progress_store.dart';
import 'package:dailygrid/l10n/gen/app_localizations.dart';
import 'package:dailygrid/ui/game_screen.dart';
import 'package:dailygrid/ui/takuzu_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'grid_widgets.dart';
import 'pump.dart';

void main() {
  testWidgets('home lists all three puzzles and generates none', (
    tester,
  ) async {
    final model = await pumpPhone(tester);
    for (final title in ['Lights Out', 'Sudoku', 'Takuzu']) {
      await tester.scrollUntilVisible(
        find.text(title),
        200,
        scrollable: find.descendant(
          of: find.byKey(const ValueKey('home-list')),
          matching: find.byType(Scrollable),
        ),
      );
    }
    for (final difficulty in Difficulty.values) {
      for (final kind in <PuzzleKind<Object?, Object?>>[
        sudokuKind,
        takuzuKind,
      ]) {
        expect(model.dailies.ready(kind, model.today, difficulty), isNull);
      }
    }
  });

  gridWidgetTests(const TakuzuView(), takuzuKind, difficulty: Difficulty.easy);

  testWidgets('only an entry that breaks a rule counts, after 1 s', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'seen|howto|takuzu': true});
    final model = AppModel(
      ProgressStore(await SharedPreferences.getInstance()),
      clock: () => DateTime(2026, 12, 8, 12),
    );
    final daily = Daily(takuzuKind, CalendarDate(2026, 12, 8), Difficulty.easy);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: GameScreen(model: model, view: const TakuzuView(), daily: daily),
      ),
    );
    await tester.pumpAndSettle();
    final rules = takuzuKind.rules(daily.puzzle);

    /// An open cell whose wrong symbol breaks a rule or does not.
    (int, int) wrong({required bool breaking}) {
      for (var cell = 0; cell < rules.givens.length; cell++) {
        final value = 3 - rules.solution[cell];
        final board = List.of(rules.cells)..[cell] = value;
        if (!rules.isGiven(cell) &&
            takuzuClashes(board, cell).isNotEmpty == breaking) {
          return (cell, value);
        }
      }
      throw StateError('no such entry');
    }

    Future<void> enter(int cell, int value) async {
      await tapAndSettle(tester, find.byKey(ValueKey('cell-$cell')));
      final key = find.byKey(ValueKey('key-$value'));
      await tester.ensureVisible(key);
      await tester.pumpAndSettle();
      await tester.tap(key);
      await tester.pump();
    }

    final (harmless, other) = wrong(breaking: false);
    await enter(harmless, other);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Mistakes 0'), findsOneWidget);
    await enter(harmless, 0);

    final (cell, value) = wrong(breaking: true);
    await enter(cell, value);
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('Mistakes 0'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Mistakes 1'), findsOneWidget);

    // Nor does moving to another cell count the harmless one.
    await enter(cell, 0);
    await enter(harmless, other);
    await tapAndSettle(tester, find.byKey(ValueKey('cell-$cell')));
    expect(find.text('Mistakes 1'), findsOneWidget);
  });
}
