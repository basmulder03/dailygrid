import 'package:dailygrid/core/grid_rules.dart';
import 'package:dailygrid/core/grid.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/core/sudoku_kind.dart';
import 'package:flutter_test/flutter_test.dart';

import 'grid_play.dart';

void main() {
  gridPlayTests(sudokuKind, symbols: 9);

  test('notes never count, and undo and save keep them', () {
    final daily = Daily(sudokuKind, today, Difficulty.easy);
    final rules = sudokuKind.rules(daily.puzzle);
    final cell = rules.givens.indexOf(0);
    for (var digit = 1; digit <= 9; digit++) {
      expect(rules.apply(GridMove.note(cell, digit)), MoveResult.applied);
    }
    rules.apply(GridMove.note(cell, 1));
    expect(rules.notes[cell], 0x1fe);
    final saved = rules.encode();
    final other = sudokuKind.rules(daily.puzzle)
      ..restore(sudokuKind.decodeBoard(saved.board, saved.history));
    expect(other.notes[cell], 0x1fe);
    // An entry clears the notes; undo brings them back.
    other.apply(GridMove.enter(cell, other.solution[cell]));
    expect(other.notes[cell], 0);
    other.undo();
    expect(other.notes[cell], 0x1fe);
    other.restart();
    expect(other.notes[cell], 0);
  });

  group('notes cleared from peers', () {
    final daily = Daily(sudokuKind, today, Difficulty.easy);
    GridRules fresh() => sudokuKind.rules(daily.puzzle);

    // Two empty cells in one row, and a digit to note in the second.
    (GridRules, int, int, int) setup() {
      final rules = fresh();
      for (var cell = 0; cell < 81; cell++) {
        final peer = cell + 1;
        if (peer % 9 != 0 && !rules.isGiven(cell) && !rules.isGiven(peer)) {
          final digit = rules.solution[cell] % 9 + 1;
          rules
            ..apply(GridMove.note(peer, digit))
            ..apply(GridMove.note(peer, rules.solution[peer]));
          return (rules, cell, peer, digit);
        }
      }
      throw StateError('no two empty cells side by side');
    }

    test('one undo brings them back', () {
      final (rules, cell, peer, digit) = setup();
      final before = rules.notes[peer];
      expect(rules.clearNote(peer, digit), isTrue);
      rules.apply(GridMove.enter(cell, digit));
      expect(rules.notes[peer], isNot(before));
      expect(rules.undo(), isTrue);
      expect(rules.notes[peer], before);
      expect(rules.cells[cell], 0);
    });

    test('are kept by save and resume, and old saves still load', () {
      final (rules, cell, peer, digit) = setup();
      final before = rules.notes[peer];
      rules.clearNote(peer, digit);
      rules.apply(GridMove.enter(cell, digit));
      final saved = rules.encode();
      final other = fresh()
        ..restore(sudokuKind.decodeBoard(saved.board, saved.history));
      expect(other.notes[peer], isNot(before));
      other.undo();
      expect(other.notes[peer], before);

      // An entry saved before notes were recorded has just three numbers.
      final old = fresh()
        ..restore(
          sudokuKind.decodeBoard(saved.board, [
            [cell, 0, 0],
          ]),
        );
      expect(old.undo(), isTrue);
      expect(old.cells[cell], 0);
    });

    test('a note cleared for an ignored move is not kept', () {
      final (rules, cell, peer, digit) = setup();
      rules.clearNote(peer, digit);
      rules.apply(GridMove.enter(cell, 0));
      rules.apply(GridMove.enter(cell, rules.solution[cell]));
      rules.undo();
      expect(rules.notes[peer] & (1 << (digit - 1)), 0);
    });

    test('a peer is recorded even if its number equals a saved mask', () {
      // Cell 0 and its row peers 1 and 3: the mask 3 of peer 1 is also the
      // number of peer 3.
      const cell = 0;
      const a = 1;
      const b = 3;
      final rules = GridRules(
        givens: List.filled(81, 0),
        solution: List.filled(81, 1),
        symbols: 9,
        nextHint: (_) => null,
        notesAllowed: true,
        clashes: (_, _) => const [],
      );
      rules
        ..apply(GridMove.note(a, 1))
        ..apply(GridMove.note(a, 2))
        ..apply(GridMove.note(b, 1));
      expect(rules.notes[a], 3);
      // Clearing a records (a, 3); b must still be recorded although b == 3
      // is in the list.
      expect(rules.clearNote(a, 1), isTrue);
      expect(rules.clearNote(a, 2), isTrue);
      expect(rules.clearNote(b, 1), isTrue);
      rules.apply(GridMove.enter(cell, 1));
      expect(rules.undo(), isTrue);
      expect(rules.notes[a], 3);
      expect(rules.notes[b], 1);
    });
  });
}
