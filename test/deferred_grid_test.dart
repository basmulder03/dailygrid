/// Grid rules that defer mistakes, on a Sudoku.
library;

import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/grid.dart';
import 'package:dailygrid/core/grid_rules.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/core/sudoku.dart';
import 'package:dailygrid/core/sudoku_explain.dart';
import 'package:dailygrid/core/sudoku_kind.dart';
import 'package:dailygrid/data/app_model.dart';
import 'package:dailygrid/data/game_session.dart';
import 'package:dailygrid/data/progress_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _DeferredKind extends SudokuKind {
  const _DeferredKind();

  @override
  GridRules rules(SudokuPuzzle puzzle) => GridRules(
    givens: puzzle.givens,
    solution: puzzle.solution,
    symbols: 9,
    nextHint: (_) => null,
    clashes: sudokuClashes,
    deferred: true,
  );
}

void main() {
  late AppModel model;
  final daily = Daily(
    const _DeferredKind(),
    const CalendarDate(2026, 12, 8),
    Difficulty.medium,
  );

  GameSession<SudokuPuzzle, GridMove> open() => GameSession(model, daily);
  GridRules rulesOf(GameSession<SudokuPuzzle, GridMove> s) =>
      s.rules as GridRules;

  Future<GameSession<SudokuPuzzle, GridMove>> start() async {
    SharedPreferences.setMockInitialValues({});
    model = AppModel(
      ProgressStore(await SharedPreferences.getInstance()),
      clock: () => DateTime(2026, 12, 8, 12),
    );
    return open();
  }

  /// An open cell and a wrong value for it that breaks a rule or does not.
  (int, int) wrong(GridRules rules, {required bool breaking}) {
    for (var cell = 0; cell < 81; cell++) {
      for (var value = 1; value <= 9; value++) {
        if (rules.isGiven(cell) || value == rules.solution[cell]) continue;
        final board = List.of(rules.cells)..[cell] = value;
        if (sudokuClashes(board, cell).isNotEmpty == breaking) {
          return (cell, value);
        }
      }
    }
    throw StateError('no such entry');
  }

  testWidgets('cycling through values on one cell is free', (tester) async {
    final s = await start();
    final (cell, value) = wrong(rulesOf(s), breaking: true);
    s.press(GridMove.enter(cell, value));
    expect(rulesOf(s).isFlagged(cell), isFalse);
    for (var v = 1; v <= 9; v++) {
      s.press(GridMove.enter(cell, v));
      s.moveTo(cell);
    }
    s.press(GridMove.enter(cell, rulesOf(s).solution[cell]));
    s.settle();
    expect(s.mistakes, 0);
  });

  testWidgets('a wrong entry that breaks no rule never counts', (tester) async {
    final s = await start();
    final (cell, value) = wrong(rulesOf(s), breaking: false);
    s.press(GridMove.enter(cell, value));
    s.settle();
    expect(rulesOf(s).isWrong(cell), isTrue);
    expect(rulesOf(s).isFlagged(cell), isFalse);
    expect(s.mistakes, 0);
  });

  testWidgets('a correct value that clashes counts and survives a reload', (
    tester,
  ) async {
    final s = await start();
    final rules = rulesOf(s);
    // A harmless wrong entry in one cell, then its peer's own value.
    int? first;
    int? second;
    for (var a = 0; a < 81 && first == null; a++) {
      for (var b = 0; b < 81; b++) {
        if (rules.isGiven(a) || rules.isGiven(b) || a == b) continue;
        final board = List.of(rules.cells)..[a] = rules.solution[b];
        if (!sudokuPeers(a).contains(b) || sudokuClashes(board, a).isNotEmpty) {
          continue;
        }
        (first, second) = (a, b);
        break;
      }
    }
    final value = rules.solution[second!];
    s.press(GridMove.enter(first!, value));
    s.press(GridMove.enter(second, value));
    s.settle();
    expect(s.mistakes, 1);
    expect(rules.isFlagged(second), isTrue);
    expect(rules.isFlagged(first), isFalse);

    final again = open();
    expect(again.mistakes, 1);
    expect(again.moves, 2);
    expect(rulesOf(again).isFlagged(second), isTrue);
  });

  testWidgets('erasing and undoing still counts, once', (tester) async {
    final s = await start();
    final (cell, value) = wrong(rulesOf(s), breaking: true);
    s.press(GridMove.enter(cell, value));
    s.press(GridMove.enter(cell, 0));
    s.undo();
    expect(s.mistakes, 0);
    await tester.pump(const Duration(milliseconds: 2500));
    expect(s.mistakes, 1);
    expect(rulesOf(s).isFlagged(cell), isTrue);
    s.press(GridMove.enter(cell, 0));
    s.undo();
    s.settle();
    expect(s.mistakes, 1);
  });

  /// The first open cell, and a peer that can take its value without a clash.
  (int, int) pair(GridRules rules) {
    final a = List.generate(81, (c) => c).firstWhere((c) => !rules.isGiven(c));
    final b = sudokuPeers(a).firstWhere((b) {
      final board = List.of(rules.cells)..[b] = rules.solution[a];
      return !rules.isGiven(b) && sudokuClashes(board, b).isEmpty;
    });
    return (a, b);
  }

  testWidgets('undo does not count an entry already judged clean', (
    tester,
  ) async {
    final s = await start();
    final (a, b) = pair(rulesOf(s));
    final value = rulesOf(s).solution[a];
    s.press(GridMove.enter(a, value));
    s.press(GridMove.enter(b, value));
    s.settle();
    expect(s.mistakes, 1);
    s.press(GridMove.enter(a, 0));
    s.dispose();
    final again = open();
    again.undo();
    again.settle();
    expect(rulesOf(again).cells[a], value);
    expect(again.mistakes, 1);
    expect(rulesOf(again).isFlagged(a), isFalse);
  });

  testWidgets('a hinted cell is never flagged', (tester) async {
    final s = await start();
    final (a, b) = pair(rulesOf(s));
    final value = rulesOf(s).solution[a];
    s.press(GridMove.enter(b, value));
    s.press(GridMove.enter(a, value));
    s.settle();
    expect(rulesOf(s).isFlagged(a), isTrue);
    s.press(GridMove.enter(a, 0));
    s.press(const GridMove.hint());
    expect(rulesOf(s).isHinted(a), isTrue);
    expect(rulesOf(s).cells[a], value);
    expect(rulesOf(s).isFlagged(a), isFalse);
    s.settle();
  });

  testWidgets('a reloaded pending entry counts once', (tester) async {
    final s = await start();
    final (cell, value) = wrong(rulesOf(s), breaking: true);
    s.press(GridMove.enter(cell, value));
    s.dispose();
    expect(open().mistakes, 1);
    expect(open().mistakes, 1);
  });

  testWidgets('restart drops the pending entry', (tester) async {
    final s = await start();
    final (cell, value) = wrong(rulesOf(s), breaking: true);
    s.press(GridMove.enter(cell, value));
    s.restart();
    s.settle();
    expect(s.mistakes, 0);
  });
}
