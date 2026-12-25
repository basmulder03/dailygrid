import 'dart:math';

import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/grid_rules.dart';
import 'package:dailygrid/core/lights_out_kind.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/core/sudoku_kind.dart';
import 'package:dailygrid/core/takuzu_kind.dart';
import 'package:dailygrid/data/app_model.dart';
import 'package:dailygrid/data/progress_store.dart';
import 'package:dailygrid/l10n/gen/app_localizations.dart';
import 'package:dailygrid/ui/game_screen.dart';
import 'package:dailygrid/ui/lights_out_view.dart';
import 'package:dailygrid/ui/play_helper.dart';
import 'package:dailygrid/ui/puzzle_view.dart';
import 'package:dailygrid/ui/sudoku_view.dart';
import 'package:dailygrid/ui/takuzu_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pump.dart';

const _takuzu = TakuzuView();

// Symbols 1 and 2 stand for 0 and 1.
const _solution = [
  1, 2, 1, 2, 1, 2, //
  2, 1, 2, 1, 2, 1,
  1, 1, 2, 2, 1, 2,
  2, 2, 1, 1, 2, 1,
  1, 2, 2, 1, 2, 1,
  2, 1, 1, 2, 1, 2,
];

GridRules _rules(List<int> solution, Set<int> empty) => GridRules(
  givens: [
    for (var i = 0; i < solution.length; i++)
      empty.contains(i) ? 0 : solution[i],
  ],
  solution: solution,
  symbols: 2,
  nextHint: (_) => null,
  notesAllowed: false,
  clashes: (_, _) => const [],
);

Future<void> _pumpBoard(
  WidgetTester tester,
  GridRules rules,
  Set<String> on, {
  Brightness brightness = Brightness.light,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.teal,
          brightness: brightness,
        ),
      ),
      home: Scaffold(
        body: SingleChildScrollView(
          child: _takuzu.board(
            rules,
            (move) => rules.apply(move),
            (PlayHelper h) => on.contains(h.id),
          ),
        ),
      ),
    ),
  );
}

Finder _cell(int i) => find.byKey(ValueKey('cell-$i'));

FontWeight? _weight(WidgetTester tester, int i) => tester
    .widget<Text>(find.descendant(of: _cell(i), matching: find.byType(Text)))
    .style
    ?.fontWeight;

double _luminance(Color c) {
  double lin(double v) =>
      v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b);
}

double _contrast(Color a, Color b) {
  final x = _luminance(a);
  final y = _luminance(b);
  return (max(x, y) + 0.05) / (min(x, y) + 0.05);
}

void main() {
  group('greying of completed lines', () {
    for (final brightness in Brightness.values) {
      testWidgets('keeps contrast, ${brightness.name}', (tester) async {
        final rules = _rules(_solution, {0});
        await _pumpBoard(tester, rules, {'complete'}, brightness: brightness);
        await tester.tap(_cell(0));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('key-1')));
        await tester.pump();
        await tester.tap(_cell(20));
        await tester.pump();
        // Given and entered cells, all greyed.
        for (final i in [0, 7, 35]) {
          final text = tester.widget<Text>(
            find.descendant(of: _cell(i), matching: find.byType(Text)),
          );
          final box = tester.widget<DecoratedBox>(
            find
                .descendant(of: _cell(i), matching: find.byType(DecoratedBox))
                .first,
          );
          final background = (box.decoration as BoxDecoration).color!;
          expect(background.a, 1, reason: 'opaque so the ratio is real');
          expect(
            _contrast(text.style!.color!, background),
            greaterThanOrEqualTo(4.5),
            reason: 'cell $i',
          );
        }
        expect(_weight(tester, 0), FontWeight.w300);
      });
    }

    for (final triples in [true, false]) {
      testWidgets('a full line that breaks a rule stays, triples '
          '${triples ? 'on' : 'off'}', (tester) async {
        // Row 0 is 1 1 1 2 2 2: balanced but three in a row.
        final grid = [..._solution]..setRange(0, 6, [1, 1, 1, 2, 2, 2]);
        final rules = _rules(grid, {});
        await _pumpBoard(tester, rules, {'complete', if (triples) 'triples'});
        // Columns 1 and 4 are unbalanced now, so row 0 is the only candidate.
        for (final i in [1, 4]) {
          expect(_weight(tester, i), FontWeight.bold, reason: 'cell $i');
        }
        // A line that is fine is greyed all the same.
        expect(_weight(tester, 14), FontWeight.w500);
      });
    }

    testWidgets('a full line with an identical twin is not greyed', (
      tester,
    ) async {
      final grid = [
        1, 2, 1, 2, 1, 2, //
        1, 2, 1, 2, 1, 2,
        2, 1, 2, 1, 2, 1,
        2, 1, 2, 1, 2, 1,
        2, 2, 1, 1, 2, 1,
        2, 2, 1, 1, 2, 1,
      ];
      final rules = _rules(grid, {});
      await _pumpBoard(tester, rules, {'complete'});
      // Column 0 is 1 1 2 2 2 2, so only the twin rows could grey cell 0.
      expect(_weight(tester, 0), FontWeight.bold);
    });

    testWidgets('greying changes no score', (tester) async {
      final results = <MoveResult>[];
      final rules = _rules(_solution, {0});
      await _pumpBoard(tester, rules, {'complete'});
      await tester.tap(_cell(0));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('key-1')));
      await tester.pump();
      results.add(rules.isWrong(0) ? MoveResult.mistake : MoveResult.applied);
      expect(results, [MoveResult.applied]);
      expect(rules.encode().board, containsPair('wrong', isEmpty));
      expect(rules.encode().board, containsPair('hinted', isEmpty));
    });
  });

  testWidgets('layout is the same with helpers on and off', (tester) async {
    Future<List<Rect>> layout(Set<String> on) async {
      await _pumpBoard(tester, _rules(_solution, {0, 1}), on);
      await tester.tap(_cell(0));
      await tester.pump();
      return [
        tester.getRect(find.byType(AspectRatio)),
        tester.getRect(find.byType(SingleChildScrollView)),
        for (var i = 0; i < 36; i++) tester.getRect(_cell(i)),
        for (var v = 0; v < 3; v++)
          tester.getRect(find.byKey(ValueKey('key-$v'))),
        tester.getRect(find.byTooltip('Hint')),
      ];
    }

    final off = await layout({});
    final on = await layout({for (final h in _takuzu.helpers) h.id});
    expect(on, off);
    expect(find.textContaining('Row 1'), findsOneWidget);
  });

  group('selected line counts', () {
    testWidgets('only the selected row and column, and none unselected', (
      tester,
    ) async {
      await _pumpBoard(tester, _rules(_solution, {0, 1, 8}), {'counts'});
      expect(find.textContaining('Row'), findsNothing);
      await tester.tap(_cell(8));
      await tester.pump();
      expect(find.textContaining('Row 2:'), findsOneWidget);
      expect(find.textContaining('Column 3:'), findsOneWidget);
      expect(find.textContaining('Row 1:'), findsNothing);
      await tester.tap(_cell(0));
      await tester.pump();
      expect(find.textContaining('Row 1:'), findsOneWidget);
      expect(find.textContaining('Row 2:'), findsNothing);
    });

    testWidgets('the switch is on by default and is kept', (tester) async {
      final model = await pumpPhone(tester, width: 320);
      expect(model.helperOn(takuzuKind, 'counts', defaultOn: true), isTrue);
      await tapAndSettle(tester, find.byTooltip('Settings'));
      final tile = find.widgetWithText(
        SwitchListTile,
        'Show remaining 0s and 1s',
      );
      expect(tester.widget<SwitchListTile>(tile).value, isTrue);
      await tapAndSettle(tester, tile);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('setting|helper|takuzu|counts'), isFalse);
      // The other Takuzu helpers stay as they were.
      for (final id in ['peers', 'complete', 'triples']) {
        expect(model.helperOn(takuzuKind, id, defaultOn: true), isTrue);
      }
    });
  });

  group('one action row at 360 dp and 2x text', () {
    Future<void> openGame(
      WidgetTester tester,
      PuzzleKind<Object?, Object?> kind,
      PuzzleView<Object?, Object?> view,
    ) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      SharedPreferences.setMockInitialValues({'seen|howto|${kind.id}': true});
      final model = AppModel(
        ProgressStore(await SharedPreferences.getInstance()),
        clock: () => DateTime(2026, 12, 8, 12),
      );
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: GameScreen(
            model: model,
            view: view,
            daily: Daily(kind, CalendarDate(2026, 12, 8), Difficulty.easy),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    void sameRow(WidgetTester tester, List<Finder> actions) {
      final tops = <double>[];
      for (final action in actions) {
        expect(action, findsOneWidget);
        tester.ensureVisible(action);
        tops.add(tester.getCenter(action).dy);
      }
      expect(tops.toSet(), hasLength(1), reason: '$tops');
    }

    testWidgets('Takuzu', (tester) async {
      await openGame(tester, takuzuKind, _takuzu);
      await tester.ensureVisible(find.byTooltip('Hint'));
      await tester.pumpAndSettle();
      sameRow(tester, [
        find.byTooltip('Hint'),
        find.byTooltip('Undo'),
        find.byTooltip('Restart'),
      ]);
      // The 0 and 1 keys are a row of their own.
      expect(
        tester.getCenter(find.byKey(const ValueKey('key-1'))).dy,
        isNot(tester.getCenter(find.byTooltip('Hint')).dy),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('Sudoku', (tester) async {
      await openGame(tester, sudokuKind, const SudokuView());
      await tester.ensureVisible(find.byTooltip('Hint'));
      await tester.pumpAndSettle();
      sameRow(tester, [
        find.byTooltip('Notes'),
        find.byTooltip('Hint'),
        find.byTooltip('Undo'),
        find.byTooltip('Restart'),
      ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Lights Out', (tester) async {
      await openGame(tester, lightsOutKind, const LightsOutView());
      final undo = find.byTooltip('Undo');
      final restart = find.byTooltip('Restart');
      await tester.ensureVisible(restart);
      await tester.pumpAndSettle();
      sameRow(tester, [undo, restart]);
      expect(tester.takeException(), isNull);
    });
  });
}
