import 'package:dailygrid/core/grid.dart';
import 'package:dailygrid/core/mines.dart';
import 'package:dailygrid/core/mines_solver.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:flutter_test/flutter_test.dart';

import 'brute_mines.dart';

const seeds = 100;

void apply(List<int> view, MinesPuzzle puzzle, MinesDeduction step) {
  if (step.mine) {
    view[step.cell] = minesMine;
  } else {
    openMines(view, puzzle.mines, puzzle.width, step.cell);
  }
}

/// Replays the puzzle's steps from the opening: they open every safe cell, and
/// each is forced (no layout fits with the other value), so there is only one
/// solution. The level asked for is needed.
void check(MinesPuzzle puzzle, Difficulty difficulty, String reason) {
  final (width, height, count) = minesShape(difficulty);
  final cells = width * height;
  expect(puzzle.mines, hasLength(cells), reason: reason);
  expect(puzzle.mines.where((m) => m == 1), hasLength(count), reason: reason);
  final view = puzzle.opening();
  expect(view[puzzle.start], 0, reason: reason);
  for (final step in puzzle.steps) {
    expect(view[step.cell], minesHidden, reason: reason);
    expect(puzzle.mines[step.cell], step.mine ? 1 : 0, reason: reason);
    // The brute force's binomial overflows with more cells than this unopened.
    if (view.where((v) => v < 0).length <= 64) {
      final shown = {
        for (var i = 0; i < cells; i++)
          if (view[i] >= 0) i: view[i],
      };
      final other = {step.cell: !step.mine};
      expect(
        bruteMines(shown, width, cells, count, fixed: other),
        0,
        reason: '$reason, cell ${step.cell}',
      );
    }
    apply(view, puzzle, step);
  }
  expect(view.where((v) => v < 0), hasLength(count), reason: reason);
  expect(puzzle.rating, difficulty.index + 1, reason: reason);
  // Easier techniques alone get stuck.
  final easier = puzzle.opening();
  MinesDeduction? next() =>
      nextMinesDeduction(easier, width, count, maxLevel: difficulty.index);
  for (var step = next(); step != null; step = next()) {
    apply(easier, puzzle, step);
  }
  expect(easier.where((v) => v < 0).length, greaterThan(count), reason: reason);
}

void main() {
  for (final difficulty in Difficulty.values) {
    test('$seeds ${difficulty.name} puzzles: no guessing, rated right', () {
      var fromBank = 0;
      final times = <int>[];
      for (var i = 0; i < seeds; i++) {
        final seed = 'test|$i|${difficulty.name}';
        final watch = Stopwatch()..start();
        final puzzle = const MinesV1().generate(seed, difficulty);
        times.add(watch.elapsedMilliseconds);
        if (puzzle.fromBank) fromBank++;
        final again = const MinesV1().generate(seed, difficulty);
        expect(again.mines, puzzle.mines, reason: seed);
        expect(again.start, puzzle.start, reason: seed);
        check(puzzle, difficulty, seed);
      }
      times.sort();
      final total = times.reduce((a, b) => a + b);
      // ignore: avoid_print
      print(
        'mines ${difficulty.name}: median ${times[seeds ~/ 2]} ms, '
        'worst ${times.last} ms, total $total ms, bank $fromBank/$seeds',
      );
      expect(fromBank, 0);
      expect(times.last, lessThan(4000));
      expect(total, lessThan(40000));
    });

    test('the ${difficulty.name} bank, mirrored', () {
      final boards = <String>{};
      for (var i = 0; i < 60; i++) {
        // No attempts at all: always the bank.
        final puzzle = const MinesV1(
          maxAttempts: 0,
        ).generate('bank|$i', difficulty);
        expect(puzzle.fromBank, isTrue);
        if (boards.add(puzzle.mines.join())) {
          check(puzzle, difficulty, 'bank|$i');
        }
      }
      // Every entry, each of the four ways round.
      expect(boards, hasLength(MinesV1.bank[difficulty.index].length * 4));
    });
  }

  test('a few attempts, then the bank', () {
    const engine = MinesV1(maxAttempts: 1);
    final used = <bool>{};
    for (var i = 0; i < 20; i++) {
      final puzzle = engine.generate('few|$i', Difficulty.hard);
      used.add(puzzle.fromBank);
      check(puzzle, Difficulty.hard, 'few|$i');
    }
    expect(used, contains(true));
  });

  test('the opening alone never solves a puzzle', () {
    const seed = 'dg1|mines|v1|probe6971|easy';
    expect(const MinesV1().generate(seed, Difficulty.easy).steps, isNotEmpty);
  });

  test('solve and validate', () {
    const engine = MinesV1();
    for (final difficulty in Difficulty.values) {
      final puzzle = engine.generate('solve', difficulty);
      final moves = engine.solve(puzzle)!;
      expect(engine.validate(puzzle, moves), isTrue);
      expect(engine.validate(puzzle, moves.sublist(0, 1)), isFalse);
      final mine = GridMove.enter(puzzle.mines.indexOf(1), 1);
      expect(engine.validate(puzzle, [...moves, mine]), isFalse);
      expect(
        engine.validate(puzzle, [...moves, const GridMove.hint()]),
        isFalse,
      );
    }
  });

  test('rivals are deterministic, sometimes slip, and faster ones win', () {
    const engine = MinesV1();
    var fast = 0;
    var slow = 0;
    var mistakes = 0;
    var hints = 0;
    for (var i = 0; i < 60; i++) {
      final puzzle = engine.generate('rival|$i', Difficulty.hard);
      List<RivalResult> play() => [
        for (var r = 0; r < MinesV1.rivalCount; r++)
          engine.simulateRival(puzzle, 'rival|$i|rival|$r', r),
      ];
      final rivals = play();
      expect(play().map((r) => r.timeMs), rivals.map((r) => r.timeMs));
      fast += rivals.first.timeMs;
      slow += rivals.last.timeMs;
      for (final rival in rivals) {
        mistakes += rival.mistakes;
        hints += rival.hints;
      }
    }
    expect(fast, lessThan(slow));
    expect(mistakes, greaterThan(0));
    expect(hints, greaterThan(0));
  });
}
