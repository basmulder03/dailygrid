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
}
