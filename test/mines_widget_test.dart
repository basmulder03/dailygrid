import 'package:dailygrid/core/grid.dart';
import 'package:dailygrid/core/mines.dart';
import 'package:dailygrid/core/mines_kind.dart';
import 'package:dailygrid/core/mines_solver.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/ui/game_actions.dart';
import 'package:dailygrid/ui/mines_board.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _puzzle = const MinesV1().generate('mines-widget', Difficulty.easy);
final _mine = _puzzle.mines.indexOf(1);

Finder _cell(int i) => find.byKey(ValueKey('cell-$i'));

String _label(WidgetTester tester, int i) =>
    tester.getSemantics(_cell(i)).label;

Future<void> _pumpBoard(
  WidgetTester tester,
  MinesRules rules, {
  double textScale = 1,
  List<MoveResult>? results,
}) async {
  tester.view.physicalSize = const Size(360 * 3, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: GameActions(
            canUndo: true,
            onUndo: () {},
            onRestart: () {},
            onSettings: () {},
            child: MinesBoard(
              rules: rules,
              onMove: (move) {
                final result = rules.apply(move);
                results?.add(result);
              },
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pump();
}

void main() {
  testWidgets(
    'the opening is shown and a tap opens a cell as the engine does',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final rules = MinesRules(_puzzle);
      await _pumpBoard(tester, rules);
      expect(rules.view, _puzzle.opening());
      expect(_label(tester, _puzzle.start), endsWith('empty'));
      final move = const MinesV1().solve(_puzzle)!.first;
      expect(_label(tester, move.cell), endsWith('hidden'));
      await _tap(tester, _cell(move.cell));
      final expected = _puzzle.opening();
      openMines(expected, _puzzle.mines, _puzzle.width, move.cell);
      expect(rules.view, expected);
      expect(_label(tester, move.cell), isNot(endsWith('hidden')));
      semantics.dispose();
    },
  );

  testWidgets('long press and flag mode flag and unflag; a flag protects', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final rules = MinesRules(_puzzle);
    final results = <MoveResult>[];
    await _pumpBoard(tester, rules, results: results);
    await tester.longPress(_cell(_mine));
    await tester.pump();
    expect(_label(tester, _mine), endsWith('flagged'));
    expect(find.text('Mines left: 9'), findsOneWidget);
    await _tap(tester, _cell(_mine));
    expect(results.last, MoveResult.ignored);
    await _tap(tester, find.byTooltip('Flag mode'));
    await _tap(tester, _cell(_mine));
    expect(rules.isFlagged(_mine), isFalse);
    await _tap(tester, _cell(_mine));
    expect(rules.isFlagged(_mine), isTrue);
    expect(rules.undo(), isTrue);
    expect(rules.isFlagged(_mine), isFalse);
    semantics.dispose();
  });

  testWidgets('opening a mine is one mistake and the game goes on to a win', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final rules = MinesRules(_puzzle);
    final results = <MoveResult>[];
    await _pumpBoard(tester, rules, results: results);
    await _tap(tester, _cell(_mine));
    expect(results, [MoveResult.mistake]);
    expect(_label(tester, _mine), endsWith('mine, mistake'));
    // Not counted again, even after a restart.
    rules.restart();
    expect(rules.view, _puzzle.opening());
    expect(rules.apply(GridMove.enter(_mine, 1)), MoveResult.applied);
    for (final move in const MinesV1().solve(_puzzle)!) {
      expect(rules.solved, isFalse);
      if (rules.view[move.cell] == minesHidden) {
        await _tap(tester, _cell(move.cell));
      }
    }
    expect(rules.solved, isTrue);
    semantics.dispose();
  });

  testWidgets('a restored game is drawn', (tester) async {
    final semantics = tester.ensureSemantics();
    final rules = MinesRules(_puzzle)..apply(GridMove.note(_mine, 1));
    final restored = MinesRules(_puzzle)..restore(rules.encode());
    await _pumpBoard(tester, restored);
    expect(_label(tester, _mine), endsWith('flagged'));
    semantics.dispose();
  });

  testWidgets('at 360 dp and 2x text nothing overflows, actions on one line', (
    tester,
  ) async {
    final hard = const MinesV1().generate('mines-widget', Difficulty.hard);
    await _pumpBoard(tester, MinesRules(hard), textScale: 2);
    expect(tester.takeException(), isNull);
    final buttons = find.byType(IconButton);
    expect(buttons, findsNWidgets(4));
    final tops = {
      for (var i = 0; i < 4; i++) tester.getTopLeft(buttons.at(i)).dy,
    };
    expect(tops, hasLength(1));
    expect(tester.getRect(buttons.last).right, lessThanOrEqualTo(360));
  });
}
