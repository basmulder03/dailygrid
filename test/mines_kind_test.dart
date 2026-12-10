import 'dart:convert';

import 'package:dailygrid/core/grid.dart';
import 'package:dailygrid/core/mines.dart';
import 'package:dailygrid/core/mines_kind.dart';
import 'package:dailygrid/core/mines_solver.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:flutter_test/flutter_test.dart';

final _puzzle = const MinesV1().generate('mines-widget', Difficulty.easy);
final _mine = _puzzle.mines.indexOf(1);

void main() {
  test('the opening is shown and a move opens a cell as the engine does', () {
    final rules = MinesRules(_puzzle);
    expect(rules.view, _puzzle.opening());
    final move = const MinesV1().solve(_puzzle)!.first;
    expect(rules.apply(GridMove.enter(move.cell, 1)), MoveResult.applied);
    final expected = _puzzle.opening();
    openMines(expected, _puzzle.mines, _puzzle.width, move.cell);
    expect(rules.view, expected);
  });

  test('a note flags and unflags; a flag protects; undo takes it back', () {
    final rules = MinesRules(_puzzle);
    expect(rules.apply(GridMove.note(_mine, 1)), MoveResult.applied);
    expect(rules.isFlagged(_mine), isTrue);
    expect(rules.minesLeft, 9);
    expect(rules.apply(GridMove.enter(_mine, 1)), MoveResult.ignored);
    expect(rules.apply(GridMove.note(_mine, 1)), MoveResult.applied);
    expect(rules.isFlagged(_mine), isFalse);
    expect(rules.apply(GridMove.note(_mine, 1)), MoveResult.applied);
    expect(rules.isFlagged(_mine), isTrue);
    expect(rules.undo(), isTrue);
    expect(rules.isFlagged(_mine), isFalse);
  });

  test('opening a mine is one mistake and the game goes on to a win', () {
    final rules = MinesRules(_puzzle);
    expect(rules.apply(GridMove.enter(_mine, 1)), MoveResult.mistake);
    // Not counted again, even after a restart.
    rules.restart();
    expect(rules.view, _puzzle.opening());
    expect(rules.apply(GridMove.enter(_mine, 1)), MoveResult.applied);
    for (final move in const MinesV1().solve(_puzzle)!) {
      expect(rules.solved, isFalse);
      if (rules.view[move.cell] == minesHidden) {
        rules.apply(GridMove.enter(move.cell, 1));
      }
    }
    expect(rules.solved, isTrue);
  });

  test('a hinted cell survives undo, restart and saving', () {
    final rules = MinesRules(_puzzle);
    // Follow the hints until they have opened a cell and flagged one.
    final filled = <int, int>{};
    while (filled.length < 2) {
      final hint = rules.explainHint()!;
      expect(rules.fillHint(hint), MoveResult.applied);
      filled[hint.value] = hint.cell;
    }
    final safe = filled[0]!;
    final mine = filled[1]!;
    expect(rules.apply(GridMove.note(mine, 1)), MoveResult.ignored);
    expect(rules.canUndo, isFalse);
    rules.restart();
    final saved = rules.encode();
    final restored = MinesRules(_puzzle)
      ..restore(minesKind.decodeBoard(saved.board, saved.history));
    for (final r in [rules, restored]) {
      expect(r.view[safe], greaterThanOrEqualTo(0));
      expect(r.isFlagged(mine), isTrue);
      expect(r.isHinted(mine), isTrue);
    }
  });

  test('a save from before hints still loads', () {
    final rules = MinesRules(_puzzle)
      ..restore(
        minesKind.decodeBoard(<String, dynamic>{
          'opened': <int>[],
          'flags': [_mine],
          'wrong': <int>[],
        }, <dynamic>[]),
      );
    expect(rules.isFlagged(_mine), isTrue);
    expect(rules.isHinted(_mine), isFalse);
  });

  test('a saved game comes back; a broken one is refused', () {
    final rules = MinesRules(_puzzle);
    final other = _puzzle.mines.lastIndexOf(1);
    rules.apply(GridMove.enter(_mine, 1));
    rules.apply(GridMove.enter(const MinesV1().solve(_puzzle)!.first.cell, 1));
    rules.apply(GridMove.note(other, 1));
    final saved = rules.encode();
    SavedBoard read(Object board, Object history) => minesKind.decodeBoard(
      jsonDecode(jsonEncode(board)),
      jsonDecode(jsonEncode(history)),
    );
    final restored = MinesRules(_puzzle)
      ..restore(read(saved.board, saved.history));
    expect(restored.view, rules.view);
    expect(restored.isFlagged(other), isTrue);
    expect(restored.canUndo, isTrue);
    restored.restart();
    expect(restored.apply(GridMove.enter(_mine, 1)), MoveResult.applied);
    for (final board in [
      {
        'opened': <int>[],
        'flags': [64],
        'wrong': <int>[],
      },
      {
        'opened': [_mine],
        'flags': <int>[],
        'wrong': <int>[],
      },
      {
        'opened': <int>[],
        'flags': [_puzzle.start],
        'wrong': <int>[],
      },
    ]) {
      expect(
        () => MinesRules(_puzzle).restore(read(board, <int>[])),
        throwsFormatException,
      );
    }
  });

  test('cache encoding keeps the puzzle and the bank flag', () {
    for (final difficulty in Difficulty.values) {
      for (final engine in const [MinesV1(), MinesV1(maxAttempts: 0)]) {
        final puzzle = engine.generate('cache', difficulty);
        expect(puzzle.fromBank, engine.maxAttempts == 0);
        final json = jsonDecode(jsonEncode(minesKind.encodePuzzle(puzzle)));
        final back = minesKind.decodePuzzle(json, difficulty);
        expect(back.mines, puzzle.mines);
        expect(back.start, puzzle.start);
        expect(back.difficulty, difficulty);
        expect(back.fromBank, puzzle.fromBank);
        List<Object> steps(MinesPuzzle p) => [
          for (final s in p.steps) '${s.technique} ${s.cell} ${s.mine}',
        ];
        expect(steps(back), steps(puzzle));
        final other = Difficulty.values[(difficulty.index + 1) % 3];
        expect(
          () => minesKind.decodePuzzle(json, other),
          throwsFormatException,
        );
      }
    }
  });

  test('cache decoding checks the board', () {
    void rejects(List<int> mines, int start) => expect(
      () => minesKind.decodePuzzle({
        'mines': mines,
        'start': start,
        'bank': false,
      }, Difficulty.easy),
      throwsFormatException,
    );
    final mines = _puzzle.mines;
    final start = _puzzle.start;
    final safe = mines.lastIndexOf(0);
    rejects(mines.sublist(1), start);
    rejects([...mines]..[_mine] = 2, start);
    rejects([...mines]..[_mine] = 0, start);
    rejects([...mines]..[safe] = 1, start);
    rejects(mines, -1);
    rejects(mines, mines.length);
    rejects(mines, _mine);
    // A safe start that is not a zero.
    final opening = _puzzle.opening();
    rejects(mines, opening.indexWhere((v) => v > 0));
    // Mines in a block, away from the start: logic cannot finish it.
    rejects([for (var i = 0; i < 64; i++) i >= 54 ? 1 : 0], 0);
  });
}
