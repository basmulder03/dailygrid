import 'package:dailygrid/core/grid_rules.dart';
import 'package:dailygrid/core/hint.dart';
import 'package:dailygrid/l10n/gen/app_localizations.dart';
import 'package:dailygrid/ui/board_colors.dart';
import 'package:dailygrid/ui/game_actions.dart';
import 'package:dailygrid/ui/play_helper.dart';
import 'package:dailygrid/ui/sudoku_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _solution = [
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

// Cell 0 is empty; everything else is given.
GridRules _rules() => GridRules(
  givens: [for (var i = 0; i < 81; i++) i == 0 ? 0 : _solution[i]],
  solution: _solution,
  symbols: 9,
  nextHint: (_) => null,
  notesAllowed: true,
  clashes: (_, _) => const [],
);

Finder _cell(int i) => find.byKey(ValueKey('cell-$i'));
Finder _key(int v) => find.byKey(ValueKey('key-$v'));

Future<void> _pump(
  WidgetTester tester,
  Set<String> on, {
  ValueNotifier<HintExplanation?>? hint,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final rules = _rules();
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SingleChildScrollView(
          child: ValueListenableBuilder(
            valueListenable: hint ?? ValueNotifier(null),
            builder: (context, open, _) => GameActions(
              canUndo: false,
              onUndo: () {},
              onRestart: () {},
              openHint: open,
              onHint: () {},
              onFillHint: () {},
              child: const SudokuView().board(
                rules,
                (move) => rules.apply(move as dynamic),
                (PlayHelper h) => on.contains(h.id),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The ring painted over a cell, if any.
Border? _ring(WidgetTester tester, int i) {
  for (final c in tester.widgetList<Container>(
    find.descendant(of: _cell(i), matching: find.byType(Container)),
  )) {
    final d = c.foregroundDecoration;
    if (d is BoxDecoration && d.border is Border) return d.border as Border;
  }
  return null;
}

bool _keyActive(WidgetTester tester, int v) =>
    tester.widget<FilledButton>(_key(v)).style?.side != null;

/// Cells holding [digit] that have a ring, besides [except].
Set<int> _ringed(WidgetTester tester, {int? except}) => {
  for (var i = 0; i < 81; i++)
    if (i != except && _ring(tester, i) != null) i,
};

void main() {
  final fives = {
    for (var i = 0; i < 81; i++)
      if (_solution[i] == 5 && i != 0) i,
  };

  testWidgets('tapping a filled cell outlines every cell with its digit', (
    tester,
  ) async {
    await _pump(tester, {'sameDigit'});
    await tester.tap(_cell(fives.first));
    await tester.pump();
    // The selected cell has its own ring; all the others have one too.
    expect(_ringed(tester), fives);
    expect(_ringed(tester).length, 8);
    expect(_keyActive(tester, 5), isTrue);
    expect(_keyActive(tester, 4), isFalse);
  });

  testWidgets('choosing a digit on the pad outlines its placed cells', (
    tester,
  ) async {
    await _pump(tester, {'sameDigit'});
    // No cell is selected.
    await tester.tap(_key(5));
    await tester.pump();
    expect(_ringed(tester), fives);
    expect(_keyActive(tester, 5), isTrue);
    await tester.tap(_key(7));
    await tester.pump();
    expect(_keyActive(tester, 5), isFalse);
    expect(_keyActive(tester, 7), isTrue);
    // Tapping a cell goes back to following the cell.
    await tester.tap(_cell(1));
    await tester.pump();
    expect(_keyActive(tester, 3), isTrue);
  });

  testWidgets('an open hint hides the highlight until it closes', (
    tester,
  ) async {
    final hint = ValueNotifier<HintExplanation?>(null);
    await _pump(tester, {'sameDigit'}, hint: hint);
    hint.value = const HintExplanation(
      technique: 'sudoku.hiddenSingle',
      kind: HintKind.place,
      cell: 0,
      value: 5,
      args: {'unit': 'row', 'index': 0},
    );
    await tester.pump();
    // Opening selects the hint's cell; the player then taps a filled one.
    await tester.tap(_cell(fives.first));
    await tester.pump();
    expect(_ringed(tester, except: fives.first), isEmpty);
    hint.value = null;
    await tester.pump();
    expect(_ringed(tester), fives);
  });

  testWidgets('the helper off disables both ways', (tester) async {
    await _pump(tester, {});
    await tester.tap(_cell(fives.first));
    await tester.pump();
    expect(_ringed(tester, except: fives.first), isEmpty);
    await tester.tap(_key(5), warnIfMissed: false);
    await tester.pump();
    expect(_ringed(tester, except: fives.first), isEmpty);
    expect(_keyActive(tester, 5), isFalse);
  });

  testWidgets('toggling it changes no layout', (tester) async {
    Future<List<Rect>> layout(Set<String> on) async {
      await _pump(tester, on);
      await tester.tap(_cell(fives.first));
      await tester.pump();
      return [
        for (var i = 0; i < 81; i++) tester.getRect(_cell(i)),
        for (var v = 0; v < 10; v++) tester.getRect(_key(v)),
        tester.getRect(find.byTooltip('Hint')),
        tester.getRect(find.byType(SingleChildScrollView)),
      ];
    }

    final off = await layout({});
    final on = await layout({'sameDigit'});
    expect(on, off);
  });

  test('the highlight is not tint alone', () {
    final colors = ColorScheme.fromSeed(seedColor: Colors.indigo);
    final plain = cellLook(colors);
    final same = cellLook(colors, sameDigit: true);
    expect(same.outline, isNotNull);
    expect(same.background, isNot(plain.background));
  });

  test('conflict, hinted and wrong cells keep the same-digit ring', () {
    final colors = ColorScheme.fromSeed(seedColor: Colors.indigo);
    for (final look in [
      cellLook(colors, sameDigit: true, conflict: true),
      cellLook(colors, sameDigit: true, hinted: true),
      cellLook(colors, sameDigit: true, wrong: true),
    ]) {
      expect(look.outline, isNotNull);
      expect(look.outlineWidth, 2);
    }
    expect(cellLook(colors, conflict: true).outline, isNull);
    expect(cellLook(colors, hinted: true).outline, isNull);
  });

  testWidgets('a focused active key keeps the primary focus border', (
    tester,
  ) async {
    await _pump(tester, {'sameDigit'});
    await tester.tap(_key(5));
    await tester.pump();
    final side = tester.widget<FilledButton>(_key(5)).style!.side!;
    final colors = Theme.of(tester.element(_key(5))).colorScheme;
    final active = side.resolve({})!;
    final focused = side.resolve({WidgetState.focused})!;
    expect(focused.color, colors.primary);
    expect(focused.width, 2);
    expect(focused, isNot(active));
  });
}
