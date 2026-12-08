import 'package:dailygrid/core/grid.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/core/sudoku.dart';
import 'package:dailygrid/core/sudoku_kind.dart';
import 'package:flutter_test/flutter_test.dart';

import 'brute_sudoku.dart';

const seeds = 100;

/// One solution, the stated one, needing exactly the level asked for.
void check(SudokuPuzzle puzzle, Difficulty difficulty, String reason) {
  final level = difficulty.index + 1;
  final (count, solution) = bruteSudoku(puzzle.givens);
  expect(count, 1, reason: reason);
  expect(puzzle.solution, solution, reason: reason);
  expect(puzzle.rating, level, reason: reason);
  if (difficulty == Difficulty.easy) {
    final givens = puzzle.givens.where((v) => v != 0).length;
    expect(givens, greaterThanOrEqualTo(36), reason: reason);
  }
  expect(analyseSudoku(puzzle.givens).solved, isTrue, reason: reason);
  expect(
    analyseSudoku(puzzle.givens, maxLevel: level).solved,
    isTrue,
    reason: reason,
  );
  if (level > 1) {
    expect(
      analyseSudoku(puzzle.givens, maxLevel: level - 1).solved,
      isFalse,
      reason: reason,
    );
  }
}

void main() {
  test('the brute force solver counts', () {
    expect(bruteSudoku(List.filled(81, 0)).$1, 2);
    expect(bruteSudoku([5, 5, ...List.filled(79, 0)]).$1, 0);
  });

  for (final difficulty in Difficulty.values) {
    test('$seeds ${difficulty.name} puzzles: unique and rated right', () {
      var fromBank = 0;
      final times = <int>[];
      for (var i = 0; i < seeds; i++) {
        final seed = 'test|$i|${difficulty.name}';
        final watch = Stopwatch()..start();
        final puzzle = const SudokuV1().generate(seed, difficulty);
        times.add(watch.elapsedMilliseconds);
        if (puzzle.fromBank) fromBank++;
        check(puzzle, difficulty, seed);
      }
      times.sort();
      final total = times.reduce((a, b) => a + b);
      // ignore: avoid_print
      print(
        'sudoku ${difficulty.name}: median ${times[seeds ~/ 2]} ms, '
        'worst ${times.last} ms, total $total ms, bank $fromBank/$seeds',
      );
      expect(fromBank, lessThanOrEqualTo(1));
      // Ceilings with room for a busy machine. A phone is several times
      // slower, and generates off the UI thread.
      expect(times.last, lessThan(4000));
      expect(total, lessThan(40000));
    });

    test('the ${difficulty.name} bank, as is and transformed', () {
      for (final text in SudokuV1.bank[difficulty.index]) {
        final givens = [for (final c in text.split('')) int.parse(c)];
        final analysis = analyseSudoku(givens);
        check(
          SudokuPuzzle(
            givens: givens,
            solution: analysis.values,
            difficulty: difficulty,
            steps: analysis.steps,
          ),
          difficulty,
          text,
        );
      }
      final boards = <String>{};
      for (var i = 0; i < seeds; i++) {
        // No attempts at all: always the bank.
        final puzzle = const SudokuV1(
          maxAttempts: 0,
        ).generate('bank|$i', difficulty);
        expect(puzzle.fromBank, isTrue);
        check(puzzle, difficulty, 'bank|$i');
        boards.add(puzzle.givens.join());
      }
      expect(boards, hasLength(seeds));
    });
  }

  test('solve and validate', () {
    const engine = SudokuV1();
    final puzzle = engine.generate('solve', Difficulty.medium);
    final moves = engine.solve(puzzle)!;
    expect(moves, hasLength(puzzle.givens.where((v) => v == 0).length));
    expect(engine.validate(puzzle, moves), isTrue);
    expect(engine.validate(puzzle, moves.sublist(1)), isFalse);
    final given = puzzle.givens.indexWhere((v) => v != 0);
    expect(
      engine.validate(puzzle, [
        ...moves,
        GridMove.enter(given, puzzle.givens[given]),
      ]),
      isFalse,
    );
  });

  test('rivals are deterministic, vary and sometimes slip', () {
    var mistakes = 0;
    var hints = 0;
    var fast = 0;
    var slow = 0;
    for (var day = 0; day < 20; day++) {
      for (final difficulty in Difficulty.values) {
        final daily = Daily(sudokuKind, launchDate.addDays(day), difficulty);
        final rivals = daily.rivals();
        final again = daily.rivals();
        expect(rivals, hasLength(5));
        for (var i = 0; i < rivals.length; i++) {
          expect(again[i].timeMs, rivals[i].timeMs);
          expect(again[i].mistakes, rivals[i].mistakes);
          expect(again[i].hints, rivals[i].hints);
          mistakes += rivals[i].mistakes;
          hints += rivals[i].hints;
        }
        fast += rivals.first.timeMs;
        slow += rivals.last.timeMs;
      }
    }
    expect(mistakes, greaterThan(0));
    expect(hints, greaterThan(0));
    expect(fast, lessThan(slow));
  });
}
