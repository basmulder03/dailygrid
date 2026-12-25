import 'dart:convert';

import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/crowns.dart';
import 'package:dailygrid/core/crowns_kind.dart';
import 'package:dailygrid/core/grid.dart';
import 'package:dailygrid/core/grid_rules.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/core/sudoku_kind.dart';
import 'package:dailygrid/core/takuzu_kind.dart';
import 'package:dailygrid/data/app_model.dart';
import 'package:dailygrid/data/game_session.dart';
import 'package:dailygrid/data/progress_store.dart';
import 'package:dailygrid/l10n/gen/app_localizations.dart';
import 'package:dailygrid/ui/crowns_view.dart';
import 'package:dailygrid/ui/play_helper.dart';
import 'package:dailygrid/ui/puzzle_view.dart';
import 'package:dailygrid/ui/puzzles.dart';
import 'package:dailygrid/ui/sudoku_view.dart';
import 'package:dailygrid/ui/takuzu_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_puzzle.dart';
import 'pump.dart';

const _sudokuSolution = [
  5, 3, 4, 6, 7, 8, 9, 1, 2, //
  6, 7, 2, 1, 9, 5, 3, 4, 8,
  1, 9, 8, 3, 4, 2, 5, 6, 7,
  8, 5, 9, 7, 6, 1, 4, 2, 3,
  4, 2, 6, 8, 5, 3, 7, 9, 1,
  7, 1, 3, 9, 2, 4, 8, 5, 6,
  9, 6, 1, 5, 3, 7, 2, 8, 4,
  2, 8, 7, 4, 1, 9, 6, 3, 5,
  3, 4, 5, 2, 8, 6, 1, 7, 9,
];

// Symbols 1 and 2 stand for 0 and 1.
const _takuzuSolution = [
  1, 2, 1, 2, 1, 2, //
  2, 1, 2, 1, 2, 1,
  1, 1, 2, 2, 1, 2,
  2, 2, 1, 1, 2, 1,
  1, 2, 2, 1, 2, 1,
  2, 1, 1, 2, 1, 2,
];

GridRules _rules(List<int> solution, int symbols, Set<int> givens) => GridRules(
  givens: [
    for (var i = 0; i < solution.length; i++)
      givens.contains(i) ? solution[i] : 0,
  ],
  solution: solution,
  symbols: symbols,
  nextHint: (_) => null,
  notesAllowed: symbols == 9,
  clashes: (_, _) => const [],
);

/// Every helper of [view] off except those in [on].
bool Function(PlayHelper) _only(Set<String> on) =>
    (helper) => on.contains(helper.id);

Future<void> _pump(
  WidgetTester tester,
  PuzzleView<Object?, Object?> view,
  GridRules rules,
  Set<String> on, {
  List<MoveResult>? results,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SingleChildScrollView(
          child: view.board(rules, (move) {
            final result = rules.apply(move as GridMove);
            results?.add(result);
          }, _only(on)),
        ),
      ),
    ),
  );
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pump();
}

Finder _cell(int i) => find.byKey(ValueKey('cell-$i'));

Color? _background(WidgetTester tester, int i) =>
    (tester
                .widget<DecoratedBox>(
                  find
                      .descendant(
                        of: _cell(i),
                        matching: find.byType(DecoratedBox),
                      )
                      .first,
                )
                .decoration
            as BoxDecoration)
        .color;

bool _keyEnabled(WidgetTester tester, int value) =>
    tester.widget<FilledButton>(find.byKey(ValueKey('key-$value'))).enabled;

TextDecoration? _decoration(WidgetTester tester, int i) => tester
    .widget<Text>(find.descendant(of: _cell(i), matching: find.byType(Text)))
    .style
    ?.decoration;

bool _underlined(WidgetTester tester, int i) =>
    _decoration(tester, i)?.contains(TextDecoration.underline) ?? false;

void main() {
  const sudoku = SudokuView();
  const takuzu = TakuzuView();

  test('helper ids are unique within a puzzle and listed', () {
    for (final view in puzzleViews) {
      final ids = [for (final h in view.helpers) h.id];
      expect(ids.toSet().length, ids.length, reason: view.kind.id);
      for (final h in view.helpers) {
        expect(h.title(lookupAppLocalizations(const Locale('en'))), isNotEmpty);
        expect(
          h.description(lookupAppLocalizations(const Locale('en'))),
          isNotEmpty,
        );
        expect(h.defaultOn, isTrue);
      }
    }
    expect(sudoku.helpers, hasLength(5));
    expect(takuzu.helpers, hasLength(4));
    expect(puzzleViews.first.helpers, isEmpty);
  });

  group('Sudoku', () {
    const empty = {0, 1, 3, 40, 9, 10};
    Set<int> givens() => {
      for (var i = 0; i < 81; i++)
        if (!empty.contains(i)) i,
    };

    for (final on in [true, false]) {
      testWidgets('peer highlight ${on ? 'on' : 'off'}', (tester) async {
        final rules = _rules(_sudokuSolution, 9, givens());
        await _pump(tester, sudoku, rules, on ? {'peers'} : {});
        await _tap(tester, _cell(0));
        // Cell 1 shares the row and box, 40 shares nothing.
        final shaded = _background(tester, 1) != _background(tester, 40);
        expect(shaded, on);
        // Column and box peers too.
        expect(_background(tester, 9) != _background(tester, 40), on);
      });

      testWidgets('same digit highlight ${on ? 'on' : 'off'}', (tester) async {
        final rules = _rules(_sudokuSolution, 9, givens());
        await _pump(tester, sudoku, rules, on ? {'sameDigit'} : {});
        // Cell 2 holds 4, as does cell 22 (row 2, column 4).
        await _tap(tester, _cell(2));
        expect(_sudokuSolution[22], 4);
        final shaded = _background(tester, 22) != _background(tester, 23);
        expect(shaded, on);
      });

      testWidgets('finished digit key ${on ? 'on' : 'off'}', (tester) async {
        // Only cell 0 is empty, and the 5 belongs there: eight are placed.
        final rules = _rules(_sudokuSolution, 9, {
          for (var i = 1; i < 81; i++) i,
        });
        await _pump(tester, sudoku, rules, on ? {'fullKeys'} : {});
        await _tap(tester, _cell(0));
        expect(_keyEnabled(tester, 5), isTrue);
        // Nine of the 4 are already placed.
        expect(_keyEnabled(tester, 4), !on);
        await _tap(tester, find.byKey(const ValueKey('key-5')));
        // Now nine are placed.
        expect(_keyEnabled(tester, 5), !on);
      });

      testWidgets('clearing notes ${on ? 'on' : 'off'}', (tester) async {
        final rules = _rules(_sudokuSolution, 9, givens());
        final results = <MoveResult>[];
        await _pump(
          tester,
          sudoku,
          rules,
          on ? {'clearNotes'} : {},
          results: results,
        );
        // Notes of 5 in a peer (cell 1, same row) and a non-peer (cell 40).
        rules
          ..apply(const GridMove.note(1, 5))
          ..apply(const GridMove.note(1, 3))
          ..apply(const GridMove.note(40, 5));
        await _tap(tester, _cell(0));
        await _tap(tester, find.byKey(const ValueKey('key-5')));
        expect(rules.cells[0], 5);
        expect(rules.notes[1], on ? 1 << 2 : (1 << 4) | (1 << 2));
        expect(rules.notes[40], 1 << 4);
        // The entry itself is the only move, and a right one.
        expect(results, [MoveResult.applied]);
        expect(rules.isWrong(0), isFalse);
      });
    }

    testWidgets('clearing notes never uses the solution', (tester) async {
      final rules = _rules(_sudokuSolution, 9, givens());
      await _pump(tester, sudoku, rules, {'clearNotes'});
      rules.apply(const GridMove.note(1, 9));
      await _tap(tester, _cell(0));
      // 9 is wrong for cell 0, and is still removed from the peers' notes
      // because it is on the board, not because of the solution.
      await _tap(tester, find.byKey(const ValueKey('key-9')));
      expect(rules.notes[1], 0);
    });

    for (final on in [true, false]) {
      testWidgets('duplicate conflicts ${on ? 'on' : 'off'}', (tester) async {
        final rules = _rules(_sudokuSolution, 9, givens());
        final results = <MoveResult>[];
        await _pump(
          tester,
          sudoku,
          rules,
          on ? {'conflicts'} : {},
          results: results,
        );
        // Cell 0 is 5 and cell 1 is 3: put a 3 in cell 0 -> duplicate with 1.
        await _tap(tester, _cell(0));
        await _tap(tester, find.byKey(const ValueKey('key-3')));
        expect(_underlined(tester, 0), on);
        // The mistake counting stays as it was.
        expect(results, [MoveResult.mistake]);
      });
    }

    testWidgets('a wrong digit that repeats nothing is not flagged', (
      tester,
    ) async {
      final rules = _rules(_sudokuSolution, 9, {0});
      await _pump(tester, sudoku, rules, {'conflicts'});
      await _tap(tester, _cell(40));
      await _tap(tester, find.byKey(const ValueKey('key-2')));
      expect(rules.isWrong(40), isTrue);
      expect(_decoration(tester, 40), TextDecoration.lineThrough);
    });

    testWidgets('a correct entry is never a conflict', (tester) async {
      final rules = _rules(_sudokuSolution, 9, givens());
      await _pump(tester, sudoku, rules, {'conflicts'});
      await _tap(tester, _cell(0));
      await _tap(tester, find.byKey(const ValueKey('key-5')));
      expect(_underlined(tester, 0), isFalse);
    });
  });

  group('Takuzu', () {
    // Row 0 is left empty except its first cell; the rest is given.
    Set<int> givens(Set<int> empty) => {
      for (var i = 0; i < 36; i++)
        if (!empty.contains(i)) i,
    };

    for (final on in [true, false]) {
      testWidgets('row and column highlight ${on ? 'on' : 'off'}', (
        tester,
      ) async {
        final rules = _rules(_takuzuSolution, 2, givens({0}));
        await _pump(tester, takuzu, rules, on ? {'peers'} : {});
        await _tap(tester, _cell(0));
        expect(_background(tester, 5) != _background(tester, 35), on);
        expect(_background(tester, 30) != _background(tester, 35), on);
      });

      testWidgets('remaining counts ${on ? 'on' : 'off'}', (tester) async {
        final rules = _rules(_takuzuSolution, 2, givens({0, 1}));
        await _pump(tester, takuzu, rules, on ? {'counts'} : {});
        // Nothing is beside the lines, and nothing is shown until a cell is
        // selected.
        expect(find.textContaining('Row'), findsNothing);
        // Three taps select the cell and leave it empty again.
        for (var i = 0; i < 3; i++) {
          await _tap(tester, _cell(0));
        }
        // Row 1 still needs one 0 and one 1; column 1 one 0 and no 1.
        expect(
          find.text('Row 1: 1\u00d70 1\u00d71'),
          on ? findsOneWidget : findsNothing,
        );
        expect(
          find.text('Column 1: 1\u00d70 0\u00d71'),
          on ? findsOneWidget : findsNothing,
        );
        // Only the selected row and column, never the others.
        expect(find.textContaining('Row 2'), findsNothing);
        expect(find.textContaining('Column 2'), findsNothing);
      });

      testWidgets('completed lines ${on ? 'on' : 'off'}', (tester) async {
        final rules = _rules(_takuzuSolution, 2, givens({0}));
        await _pump(tester, takuzu, rules, on ? {'complete'} : {});
        // Everything but cell 0 is given, so every other cell is in a full line
        // and is greyed. Greyed given cells are lighter than bold.
        FontWeight? weight(int i) => tester
            .widget<Text>(
              find.descendant(of: _cell(i), matching: find.byType(Text)),
            )
            .style
            ?.fontWeight;
        expect(weight(7), on ? FontWeight.w500 : FontWeight.bold);
        expect(weight(1), on ? FontWeight.w500 : FontWeight.bold);
        await _tap(tester, _cell(0));
        await _tap(tester, find.byKey(const ValueKey('key-1')));
        await _tap(tester, _cell(7));
        expect(weight(0), on ? FontWeight.w300 : FontWeight.normal);
        expect(weight(1), on ? FontWeight.w500 : FontWeight.bold);
        expect(find.byIcon(Icons.check), findsNothing);
      });

      testWidgets('three in a row ${on ? 'on' : 'off'}', (tester) async {
        final rules = _rules(_takuzuSolution, 2, givens({1}));
        final results = <MoveResult>[];
        await _pump(
          tester,
          takuzu,
          rules,
          on ? {'triples'} : {},
          results: results,
        );
        // Row 2 is 1 1 2 2 1 2: a 1 at cell 1 of row 0 next to the 1 at
        // cell 0 and 2 makes three 1s in row 0.
        await _tap(tester, _cell(1));
        for (final cell in [0, 1, 2]) {
          expect(_underlined(tester, cell), on);
        }
        expect(_underlined(tester, 3), isFalse);
        // It is wrong, and counted once, as it was without the helper.
        expect(results, [MoveResult.mistake]);
      });
    }
  });

  group('helpers never change the score', () {
    testWidgets('same moves, same results with all helpers on or off', (
      tester,
    ) async {
      Future<List<Object?>> play(bool helpers) async {
        SharedPreferences.setMockInitialValues({});
        final model = AppModel(
          ProgressStore(await SharedPreferences.getInstance()),
          clock: () => DateTime(2026, 12, 8, 12),
        );
        final session = GameSession(
          model,
          Daily(sudokuKind, CalendarDate(2026, 12, 8), Difficulty.easy),
        );
        final rules = session.rules as GridRules;
        final open = [
          for (var c = 0; c < 81; c++)
            if (!rules.isGiven(c)) c,
        ];
        int right(int cell) => rules.solution[cell];
        // A digit that a given in the same row, column or box already holds.
        int wrong(int cell) => [for (var v = 1; v <= 9; v++) v].firstWhere(
          (v) => rules
              .clashes(List.of(rules.cells)..[cell] = v, cell)
              .any(rules.isGiven),
        );
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: SingleChildScrollView(
                child: sudoku.board(
                  rules,
                  (move) => session.press(move),
                  _only(helpers ? {for (final h in sudoku.helpers) h.id} : {}),
                ),
              ),
            ),
          ),
        );
        Future<void> key(int cell, int value) async {
          await _tap(tester, _cell(cell));
          await _tap(tester, find.byKey(ValueKey('key-$value')));
        }

        // A note, a mistake, the right entry, another mistake and an undo,
        // then a hint. No note is in a peer of an entry, which the clearing
        // helper would rightly change.
        await _tap(tester, find.byTooltip('Notes'));
        await key(open[0], wrong(open[0]));
        await _tap(tester, find.byTooltip('Notes'));
        await key(open[0], wrong(open[0]));
        session.settle();
        await key(open[0], right(open[0]));
        await key(open[1], wrong(open[1]));
        session.settle();
        session.undo();
        await _tap(tester, find.byTooltip('Hint'));
        // Stops the timer that would judge an entry undo brought back.
        session.pause();
        return [
          session.mistakes,
          session.hints,
          session.moves,
          session.solved,
          jsonEncode(rules.encode().board),
          jsonEncode(rules.encode().history),
        ];
      }

      final on = await play(true);
      expect(on[0], 2);
      expect(on[1], 1);
      expect(await play(false), on);
    });

    testWidgets('typing through the board with helpers on', (tester) async {
      final rules = _rules(_sudokuSolution, 9, {
        for (var i = 3; i < 81; i++) i,
      });
      final results = <MoveResult>[];
      await _pump(tester, sudoku, rules, {
        for (final h in sudoku.helpers) h.id,
      }, results: results);
      rules.apply(const GridMove.note(1, 5));
      await _tap(tester, _cell(0));
      await _tap(tester, find.byKey(const ValueKey('key-5')));
      await _tap(tester, _cell(1));
      await _tap(tester, find.byKey(const ValueKey('key-3')));
      expect(results, [MoveResult.applied, MoveResult.applied]);
      expect(rules.encode().board, containsPair('wrong', isEmpty));
      expect(rules.encode().board, containsPair('hinted', isEmpty));
    });
  });

  group('crowns auto cross', () {
    const crowns = CrownsView();
    final puzzle = Daily(crownsKind, crownsReleaseDate, Difficulty.easy).puzzle;
    final n = puzzle.size;

    CrownsRules fresh([CrownsPuzzle? p]) => CrownsRules(p ?? puzzle);

    /// What crowns at [placed] rule out, from nothing but their positions.
    Set<int> ruledOut(Iterable<int> placed) => {
      for (final crown in placed)
        for (var c = 0; c < n * n; c++)
          if (c != crown &&
              (c ~/ n == crown ~/ n ||
                  c % n == crown % n ||
                  puzzle.regions[c] == puzzle.regions[crown] ||
                  ((c ~/ n - crown ~/ n).abs() <= 1 &&
                      (c % n - crown % n).abs() <= 1)))
            c,
    }..removeAll(placed);

    Set<int> crossed(WidgetTester tester) => {
      for (var i = 0; i < n * n; i++)
        if (tester.getSemantics(_cell(i)).label.contains('crossed out')) i,
    };

    Future<void> place(WidgetTester tester, int cell) async {
      await _tap(tester, _cell(cell));
      await _tap(tester, find.byKey(const ValueKey('key-1')));
    }

    /// The board with [on] helpers; [only] auto cross when true.
    Future<void> pump(
      WidgetTester tester,
      CrownsRules rules, {
      bool on = true,
      List<MoveResult>? results,
    }) =>
        _pump(tester, crowns, rules, {if (on) 'auto_cross'}, results: results);

    test('it is declared, and on unless switched off', () {
      expect(crowns.helpers, hasLength(1));
      expect(crowns.helpers.single.id, 'auto_cross');
      expect(crowns.helpers.single.defaultOn, isTrue);
    });

    testWidgets('on: a crown crosses out its row, column, region and ring', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final rules = fresh();
      final results = <MoveResult>[];
      await pump(tester, rules, results: results);
      expect(crossed(tester), isEmpty);
      final crown = puzzle.solution.indexOf(1);
      await place(tester, crown);
      expect(crossed(tester), ruledOut([crown]));
      expect(crossed(tester), isNotEmpty);
      // Display only: nothing stored, nothing counted.
      expect(rules.notes.every((v) => v == 0), isTrue);
      expect(rules.encode().board, containsPair('wrong', isEmpty));
      // The tap's cross, then the key's crown.
      expect(results, [MoveResult.applied, MoveResult.applied]);
      // A second crown adds its own; erasing it takes them away again.
      final other = [
        for (var i = 0; i < n * n; i++)
          if (puzzle.solution[i] == 1 && i != crown) i,
      ].first;
      await place(tester, other);
      expect(crossed(tester), ruledOut([crown, other]));
      await _tap(tester, find.byKey(const ValueKey('key-0')));
      expect(crossed(tester), ruledOut([crown]));
      semantics.dispose();
    });

    testWidgets('off: nothing is crossed out', (tester) async {
      final semantics = tester.ensureSemantics();
      final rules = fresh();
      await pump(tester, rules, on: false);
      await place(tester, puzzle.solution.indexOf(1));
      expect(crossed(tester), isEmpty);
      semantics.dispose();
    });

    testWidgets('a note wins over the quiet cross, and stays a note', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final rules = fresh();
      await pump(tester, rules);
      final crown = puzzle.solution.indexOf(1);
      await place(tester, crown);
      final noted = ruledOut([crown]).first;
      await _tap(tester, _cell(noted));
      expect(rules.notes[noted], 1);
      expect(crossed(tester), ruledOut([crown])..remove(noted));
      semantics.dispose();
    });

    testWidgets('a wrong crown crosses out its own cells and reveals nothing', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final rules = fresh();
      final results = <MoveResult>[];
      await pump(tester, rules, results: results);
      final wrong = puzzle.solution.indexOf(0);
      await place(tester, wrong);
      // Alone it breaks no rule: nothing is counted or marked.
      expect(results, [MoveResult.applied, MoveResult.applied]);
      expect(rules.settle(), isFalse);
      final seen = crossed(tester);
      expect(seen, ruledOut([wrong]));
      final mistakes = [
        for (var i = 0; i < n * n; i++)
          if (tester.getSemantics(_cell(i)).label.contains('mistake')) i,
      ];
      expect(mistakes, isEmpty);
      // Crossed cells that really hold crowns look like any other crossed cell.
      for (final i in seen) {
        final label = tester.getSemantics(_cell(i)).label;
        expect(label, isNot(contains('mistake')));
        expect(label, isNot(contains('hint')));
      }
      expect(rules.notes.every((v) => v == 0), isTrue);

      // The same crown on a board whose solution is elsewhere (here: nowhere)
      // gives exactly the same crosses: it never looks at the solution.
      await tester.pumpWidget(const SizedBox());
      final blind = fresh(
        CrownsPuzzle(
          regions: puzzle.regions,
          solution: List.filled(n * n, 0),
          difficulty: puzzle.difficulty,
          steps: puzzle.steps,
        ),
      );
      await pump(tester, blind);
      await place(tester, wrong);
      expect(crossed(tester), seen);
      semantics.dispose();
    });
  });

  group('settings', () {
    testWidgets('switches are on by default and are kept', (tester) async {
      final model = await pumpPhone(tester, width: 320);
      await tapAndSettle(tester, find.byTooltip('Settings'));
      expect(find.text('Play helpers'), findsOneWidget);
      final peers = find.widgetWithText(
        SwitchListTile,
        'Highlight row, column and box',
      );
      expect(tester.widget<SwitchListTile>(peers).value, isTrue);
      expect(model.helperOn(sudokuKind, 'peers', defaultOn: true), isTrue);

      await tapAndSettle(tester, peers);
      expect(tester.widget<SwitchListTile>(peers).value, isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('setting|helper|sudoku|peers'), isFalse);
      expect(model.helperOn(sudokuKind, 'peers', defaultOn: true), isFalse);
      // Others stay on, and the other puzzle is separate.
      expect(model.helperOn(sudokuKind, 'sameDigit', defaultOn: true), isTrue);
      expect(model.helperOn(takuzuKind, 'peers', defaultOn: true), isTrue);

      await tapAndSettle(tester, peers);
      expect(prefs.getBool('setting|helper|sudoku|peers'), isTrue);
    });

    testWidgets('a stored choice is read, a bad one is the default', (
      tester,
    ) async {
      final model = await pumpPhone(
        tester,
        prefs: {
          'setting|helper|takuzu|counts': false,
          'setting|helper|takuzu|triples': 'no',
        },
      );
      expect(model.helperOn(takuzuKind, 'counts', defaultOn: true), isFalse);
      expect(model.helperOn(takuzuKind, 'triples', defaultOn: true), isTrue);
      expect(model.helperOn(takuzuKind, 'triples', defaultOn: false), isFalse);
      await tapAndSettle(tester, find.byTooltip('Settings'));
      expect(
        tester
            .widget<SwitchListTile>(
              find.widgetWithText(SwitchListTile, 'Show remaining 0s and 1s'),
            )
            .value,
        isFalse,
      );
    });

    testWidgets('without helpers there is no section', (tester) async {
      await pumpPhone(tester, puzzles: const [FakeView()]);
      await tapAndSettle(tester, find.byTooltip('Settings'));
      expect(find.text('Play helpers'), findsNothing);
    });

    testWidgets('the game screen follows a change', (tester) async {
      final model = await pumpPhone(
        tester,
        prefs: {'seen|howto|fake': true},
        puzzles: const [FakeHelperView()],
      );
      await openDifficulty(tester, 'fake');
      await tapAndSettle(tester, find.byKey(const ValueKey('difficulty-easy')));
      expect(find.text('helper on'), findsOneWidget);
      model.setHelper(const FakeKind(), FakeHelperView.helper.id, false);
      await tester.pump();
      expect(find.text('helper off'), findsOneWidget);
    });
  });
}
