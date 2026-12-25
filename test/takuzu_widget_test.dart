import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/core/sudoku_kind.dart';
import 'package:dailygrid/core/takuzu.dart';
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

  testWidgets('only an entry that breaks a rule counts, after 2.5 s', (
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
      await tapTo(tester, cell, value == 0 ? 'empty' : '${value - 1}');
    }

    final (harmless, other) = wrong(breaking: false);
    await enter(harmless, other);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Mistakes 0'), findsOneWidget);
    await enter(harmless, 0);

    final (cell, value) = wrong(breaking: true);
    await enter(cell, value);
    await tester.pump(const Duration(milliseconds: 2400));
    expect(find.text('Mistakes 0'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Mistakes 1'), findsOneWidget);

    // Nor does moving to another cell count the harmless one.
    await enter(cell, 0);
    await enter(harmless, other);
    await tapAndSettle(tester, find.byKey(ValueKey('cell-$cell')));
    expect(find.text('Mistakes 1'), findsOneWidget);
  });

  testWidgets('a fresh entry over its row shows no negative count until 2.5 s', (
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
    final size = takuzuSize(Difficulty.easy);

    // A row, a symbol and an open cell in that row which the solution does not
    // hold that symbol in.
    final (row, value, cell) = () {
      for (var row = 0; row < size; row++) {
        for (final value in [1, 2]) {
          for (var i = 0; i < size; i++) {
            final cell = row * size + i;
            if (!rules.isGiven(cell) && rules.solution[cell] != value) {
              return (row, value, cell);
            }
          }
        }
      }
      throw StateError('no such entry');
    }();

    Future<void> enter(int cell, int value) async {
      await tester.ensureVisible(find.byKey(ValueKey('cell-$cell')));
      await tester.pumpAndSettle();
      await tapTo(tester, cell, '${value - 1}');
    }

    // The row then holds all of the symbol it can, each in its right place.
    for (var i = 0; i < size; i++) {
      final other = row * size + i;
      if (!rules.isGiven(other) && rules.solution[other] == value) {
        await enter(other, value);
      }
    }

    // One more of the symbol is one too many, but it is not counted yet.
    await enter(cell, value);
    await tester.pump(const Duration(seconds: 2));
    expect(find.textContaining('-1\u00d7'), findsNothing);
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Row ${row + 1}: -1\u00d7'), findsOneWidget);
  });

  testWidgets('a legal entry changes the counts strip at once', (tester) async {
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

    // An open cell in row 1 that the solution holds as 0. A tap on an empty
    // cell enters 1 at once, so the strip is read first from a given of the row.
    final size = takuzuSize(Difficulty.easy);
    final cells = [for (var i = 0; i < rules.givens.length; i++) i];
    final cell = cells.firstWhere(
      (i) => i < size && !rules.isGiven(i) && rules.solution[i] == 1,
    );
    final given = cells.firstWhere((i) => i < size && rules.isGiven(i));

    await tapAndSettle(tester, find.byKey(ValueKey('cell-$given')));
    final before = tester.widget<Text>(find.textContaining('Row 1: ')).data;
    await tester.tap(find.byKey(ValueKey('cell-$cell')));
    await tester.pump();

    final after = tester.widget<Text>(find.textContaining('Row 1: ')).data;
    expect(after, isNot(before));
  });
}
