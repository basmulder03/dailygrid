/// Nothing marks or counts a mistake while the change that made it is fresh.
library;

import 'package:dailygrid/core/bridges_kind.dart';
import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/crowns_kind.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/core/sudoku_kind.dart';
import 'package:dailygrid/core/takuzu_kind.dart';
import 'package:dailygrid/data/app_model.dart';
import 'package:dailygrid/data/progress_store.dart';
import 'package:dailygrid/l10n/gen/app_localizations.dart';
import 'package:dailygrid/ui/bridges_view.dart';
import 'package:dailygrid/ui/crowns_view.dart';
import 'package:dailygrid/ui/game_screen.dart';
import 'package:dailygrid/ui/puzzle_view.dart';
import 'package:dailygrid/ui/sudoku_view.dart';
import 'package:dailygrid/ui/takuzu_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _date = CalendarDate(2026, 12, 8);
const _almost = Duration(milliseconds: 2300);
const _rest = Duration(milliseconds: 300);

Future<P> _open<P>(
  WidgetTester tester,
  PuzzleView<Object?, Object?> view,
  PuzzleKind<P, Object?> kind,
) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'seen|howto|${kind.id}': true});
  final model = AppModel(
    ProgressStore(await SharedPreferences.getInstance()),
    clock: () => DateTime(2026, 12, 8, 12),
  );
  final daily = Daily(kind, _date, Difficulty.easy);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: GameScreen(model: model, view: view, daily: daily),
    ),
  );
  await tester.pumpAndSettle();
  return daily.puzzle;
}

Finder _cell(int i) => find.byKey(ValueKey('cell-$i'));

String _label(WidgetTester tester, Finder finder) =>
    tester.getSemantics(finder).label;

/// A tap, well inside the wait.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  /// Opens a Takuzu and fills two cells of a row with 0, so that a third 0 in
  /// the returned cell makes three in a row.
  Future<(int, List<int>)> takuzu(WidgetTester tester) async {
    final puzzle = await _open(tester, const TakuzuView(), takuzuKind);
    final rules = takuzuKind.rules(puzzle);
    final size = rules.givens.length == 36 ? 6 : 8;
    for (var cell = 0; cell < rules.givens.length; cell++) {
      final run = [cell, cell + 1, cell + 2];
      if (cell % size > size - 3 || run.any(rules.isGiven)) continue;
      final board = List.of(rules.cells);
      for (final c in run) {
        board[c] = 1;
      }
      if (rules.clashes(board, cell).isEmpty) continue;
      await _tap(tester, _cell(run[0]));
      await _tap(tester, _cell(run[1]));
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Mistakes 0'), findsOneWidget);
      return (cell + 2, run);
    }
    throw StateError('no three open cells in a row');
  }

  void unmarked(WidgetTester tester, List<int> run) {
    for (final c in run) {
      expect(_label(tester, _cell(c)), isNot(contains('mistake')));
      expect(_label(tester, _cell(c)), isNot(contains('conflict')));
    }
  }

  testWidgets('a mistake is marked and counted only after 2.5 s', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final (third, run) = await takuzu(tester);
    await _tap(tester, _cell(third));
    await tester.pump(_almost);
    unmarked(tester, run);
    expect(find.text('Mistakes 0'), findsOneWidget);
    await tester.pump(_rest);
    expect(_label(tester, _cell(third)), contains('mistake'));
    expect(_label(tester, _cell(third)), contains('conflict'));
    expect(find.text('Mistakes 1'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('moving to another cell shows it at once', (tester) async {
    final semantics = tester.ensureSemantics();
    final (third, run) = await takuzu(tester);
    await _tap(tester, _cell(third));
    unmarked(tester, run);
    // A given, so that the move itself changes nothing.
    final givens = Daily(takuzuKind, _date, Difficulty.easy).puzzle.givens;
    await _tap(tester, _cell(givens.indexWhere((v) => v != 0)));
    expect(_label(tester, _cell(third)), contains('mistake'));
    expect(find.text('Mistakes 1'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('changing the cell again restarts the wait without a flash', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final (third, run) = await takuzu(tester);
    await _tap(tester, _cell(third));
    await tester.pump(const Duration(seconds: 3));
    expect(_label(tester, _cell(third)), contains('mistake'));
    // On through 1 and empty, back to the 0 already counted.
    for (var i = 0; i < 3; i++) {
      await _tap(tester, _cell(third));
      unmarked(tester, run);
    }
    await tester.pump(_almost);
    unmarked(tester, run);
    await tester.pump(_rest);
    expect(_label(tester, _cell(third)), contains('mistake'));
    expect(find.text('Mistakes 1'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('Sudoku: a repeated digit is marked only after 2.5 s', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final puzzle = await _open(tester, const SudokuView(), sudokuKind);
    final givens = sudokuKind.rules(puzzle).givens;
    // An empty cell, and a given in its row whose digit it will repeat.
    final cell = givens.indexOf(0);
    final given = Iterable<int>.generate(
      9,
      (i) => cell ~/ 9 * 9 + i,
    ).firstWhere((i) => givens[i] != 0);
    await _tap(tester, _cell(cell));
    final key = find.byKey(ValueKey('key-${givens[given]}'));
    await tester.ensureVisible(key);
    await tester.pumpAndSettle();
    await _tap(tester, key);
    await tester.pump(_almost);
    unmarked(tester, [cell, given]);
    expect(find.text('Mistakes 0'), findsOneWidget);
    await tester.pump(_rest);
    expect(_label(tester, _cell(cell)), contains('mistake'));
    expect(_label(tester, _cell(cell)), contains('conflict'));
    expect(_label(tester, _cell(given)), contains('conflict'));
    expect(find.text('Mistakes 1'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('Crowns: a clashing crown is marked and counted only after '
      '2.5 s', (tester) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, const CrownsView(), crownsKind);
    // Two cells of the top row that do not touch. Two taps make a crown.
    const first = 0;
    const second = 2;
    await _tap(tester, _cell(first));
    await _tap(tester, _cell(first));
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Mistakes 0'), findsOneWidget);
    await _tap(tester, _cell(second));
    await _tap(tester, _cell(second));
    expect(_label(tester, _cell(second)), contains(', Crown'));
    await tester.pump(_almost);
    unmarked(tester, [first, second]);
    expect(find.text('Mistakes 0'), findsOneWidget);
    await tester.pump(_rest);
    expect(_label(tester, _cell(second)), contains('mistake'));
    expect(find.text('Mistakes 1'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('Bridges: an island is over only after 2.5 s', (tester) async {
    final semantics = tester.ensureSemantics();
    final map = (await _open(tester, const BridgesView(), bridgesKind)).map;
    final edge = Iterable<int>.generate(map.edges.length).firstWhere(
      (e) =>
          map.crossing[e].isEmpty &&
          (map.numbers[map.edges[e].$1] == 1 ||
              map.numbers[map.edges[e].$2] == 1),
    );
    final (a, b) = map.edges[edge];
    final island = find.byKey(
      ValueKey('island-${map.numbers[a] == 1 ? a : b}'),
    );
    final line = find.byKey(ValueKey('edge-$edge'));
    await tester.ensureVisible(line);
    await tester.pumpAndSettle();
    for (var i = 0; i < 2; i++) {
      await tester.tapAt(tester.getCenter(line));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(_almost);
    expect(_label(tester, line), isNot(contains('mistake')));
    expect(_label(tester, island), isNot(contains('too many')));
    await tester.pump(_rest);
    expect(_label(tester, line), contains('mistake'));
    expect(_label(tester, island), contains('too many'));
    expect(find.text('Mistakes 1'), findsOneWidget);
    semantics.dispose();
  });
}
