import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/crowns_kind.dart';
import 'package:dailygrid/core/grid_rules.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/core/sudoku_kind.dart';
import 'package:dailygrid/core/takuzu_kind.dart';
import 'package:dailygrid/data/app_model.dart';
import 'package:dailygrid/data/progress_store.dart';
import 'package:dailygrid/l10n/gen/app_localizations.dart';
import 'package:dailygrid/ui/crowns_view.dart';
import 'package:dailygrid/ui/game_screen.dart';
import 'package:dailygrid/ui/puzzle_view.dart';
import 'package:dailygrid/ui/sudoku_view.dart';
import 'package:dailygrid/ui/takuzu_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pump.dart';

Finder _cell(int i) => find.byKey(ValueKey('cell-$i'));

String _label(WidgetTester tester, int i) =>
    tester.getSemantics(_cell(i)).label;

Future<GridRules> _open(
  WidgetTester tester,
  PuzzleView<Object?, Object?> view,
  PuzzleKind<Object?, Object?> kind,
) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'seen|howto|${kind.id}': true});
  final model = AppModel(
    ProgressStore(await SharedPreferences.getInstance()),
    clock: () => DateTime(2026, 12, 8, 12),
  );
  final daily = Daily(kind, CalendarDate(2026, 12, 8), Difficulty.easy);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: GameScreen(model: model, view: view, daily: daily),
    ),
  );
  await tester.pumpAndSettle();
  return kind.rules(daily.puzzle) as GridRules;
}

/// A tap well inside the second a pending entry has.
Future<void> _tap(WidgetTester tester, int i) async {
  await tester.tap(_cell(i));
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> _undo(WidgetTester tester) async {
  await tester.ensureVisible(find.byTooltip('Undo'));
  await tester.pumpAndSettle();
  await tapAndSettle(tester, find.byTooltip('Undo'));
}

/// Each tap on [cell] shows the next of [states], and undo goes back one each.
Future<void> _cycles(WidgetTester tester, int cell, List<String> states) async {
  void shows(String state) =>
      expect(_label(tester, cell).split(', '), contains(state));
  for (final state in states) {
    await _tap(tester, cell);
    shows(state);
  }
  for (final state in states.reversed.skip(1)) {
    await _undo(tester);
    shows(state);
  }
  await _undo(tester);
  shows('empty');
  expect(_label(tester, cell), isNot(contains('no crown')));
}

/// A given cell stays, and only an open cell offers to change.
Future<void> _locked(WidgetTester tester, GridRules rules) async {
  final given = rules.givens.indexWhere((v) => v != 0);
  final open = rules.givens.indexOf(0);
  expect(tester.getSemantics(_cell(open)), isSemantics(onTapHint: 'change'));
  if (given < 0) return;
  final before = _label(tester, given);
  expect(
    tester.getSemantics(_cell(given)),
    isNot(isSemantics(onTapHint: 'change')),
  );
  await _tap(tester, given);
  await _tap(tester, given);
  expect(_label(tester, given), before);
}

void main() {
  testWidgets('Takuzu: a tap cycles empty, 0, 1, and a pass is free', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final rules = await _open(tester, const TakuzuView(), takuzuKind);
    await _locked(tester, rules);
    await _cycles(tester, rules.givens.indexOf(0), ['0', '1', 'empty']);

    final breaking = Iterable<int>.generate(rules.givens.length).firstWhere(
      (c) =>
          !rules.isGiven(c) &&
          [1, 2].any(
            (v) => rules.clashes(List.of(rules.cells)..[c] = v, c).isNotEmpty,
          ),
    );
    for (var i = 0; i < 3; i++) {
      await _tap(tester, breaking);
    }
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Mistakes 0'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('Crowns: a tap cycles empty, cross, crown, and a pass is free', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final rules = await _open(tester, const CrownsView(), crownsKind);
    await _locked(tester, rules);
    await _cycles(tester, 0, ['no crown', 'Crown', 'empty']);

    // Two crowns side by side break a rule.
    await _tap(tester, 0);
    await _tap(tester, 0);
    for (var i = 0; i < 3; i++) {
      await _tap(tester, 1);
    }
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Mistakes 0'), findsOneWidget);

    // A cross elsewhere settles the crown left pending.
    await _tap(tester, 1);
    await _tap(tester, 1);
    expect(find.text('Mistakes 0'), findsOneWidget);
    await _tap(tester, rules.givens.length - 1);
    expect(find.text('Mistakes 1'), findsOneWidget);
    semantics.dispose();
  });

  for (final (view, kind, keys)
      in <(PuzzleView<Object?, Object?>, PuzzleKind<Object?, Object?>, bool)>[
        (const TakuzuView(), takuzuKind, false),
        (const CrownsView(), crownsKind, false),
        (const SudokuView(), sudokuKind, true),
      ]) {
    testWidgets('${kind.id}: keys and notes toggle only for Sudoku', (
      tester,
    ) async {
      await _open(tester, view, kind);
      for (final control in [
        find.byKey(const ValueKey('key-0')),
        find.byKey(const ValueKey('key-1')),
        find.byTooltip('Notes'),
      ]) {
        expect(control, keys ? findsOneWidget : findsNothing);
      }
      expect(find.byTooltip('Hint'), findsOneWidget);
      expect(find.byTooltip('Undo'), findsOneWidget);
      expect(find.byTooltip('Restart'), findsOneWidget);
    });
  }

  testWidgets('a tap changes nothing while a hint is open', (tester) async {
    final semantics = tester.ensureSemantics();
    final rules = await _open(tester, const TakuzuView(), takuzuKind);
    await tester.ensureVisible(find.byTooltip('Hint'));
    await tester.pumpAndSettle();
    await tapAndSettle(tester, find.byTooltip('Hint'));
    final open = rules.givens.indexOf(0);
    final before = _label(tester, open);
    await _tap(tester, open);
    expect(before.split(', '), contains('empty'));
    expect(_label(tester, open).split(', '), contains('empty'));
    semantics.dispose();
  });
}
