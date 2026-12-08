import 'package:dailygrid/core/lights_out.dart';
import 'package:dailygrid/core/prng.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:flutter_test/flutter_test.dart';

import 'brute_force.dart';

const engine = LightsOutV1();
const seeds = 3000;

void main() {
  test('solver agrees with brute force on any board, solvable or not', () {
    final random = Xoshiro128.fromSeed('boards');
    var unsolvable = 0;
    for (var i = 0; i < 4000; i++) {
      final board = random.nextInt(1 << 25);
      final presses = minimalPresses(board);
      final expected = chaseOptimum(board);
      if (expected == null) {
        unsolvable++;
        expect(presses, isNull);
      } else {
        expect(bitCount(presses!), expected);
        expect(applyPresses(board, cellsOf(presses)), 0);
      }
    }
    // Only a quarter of all boards are solvable.
    expect(unsolvable, greaterThan(2500));
  });

  test('solve and validate reject an unsolvable board', () {
    const puzzle = LightsOutPuzzle(
      board: 1,
      optimum: 0,
      difficulty: Difficulty.easy,
    );
    expect(chaseOptimum(1), isNull);
    expect(engine.solve(puzzle), isNull);
    expect(engine.validate(puzzle, [0]), isFalse);
  });

  final means = <Difficulty, double>{};
  for (final difficulty in Difficulty.values) {
    test('$seeds ${difficulty.name} seeds are solvable and in band', () {
      final (low, high) = LightsOutV1.band(difficulty);
      final optima = <int>{};
      var total = 0;
      for (var i = 0; i < seeds; i++) {
        final puzzle = engine.generate('test|$i', difficulty);
        final optimum = chaseOptimum(puzzle.board);
        expect(optimum, puzzle.optimum, reason: 'seed $i');
        expect(optimum, inInclusiveRange(low, high), reason: 'seed $i');
        expect(engine.validate(puzzle, engine.solve(puzzle)!), isTrue);
        expect(engine.solve(puzzle), hasLength(puzzle.optimum));
        optima.add(puzzle.optimum);
        total += puzzle.optimum;
      }
      expect(optima, {low, low + 1, high});
      means[difficulty] = total / seeds;
    });
  }

  test('difficulties are measurably different', () {
    expect(means[Difficulty.medium]! - means[Difficulty.easy]!, greaterThan(3));
    expect(means[Difficulty.hard]! - means[Difficulty.medium]!, greaterThan(3));
  });

  test('the fallback board is solvable and in band', () {
    for (final difficulty in Difficulty.values) {
      final puzzle = const LightsOutV1(
        maxAttempts: 0,
      ).generate('any', difficulty);
      final (low, high) = LightsOutV1.band(difficulty);
      expect(chaseOptimum(puzzle.board), puzzle.optimum);
      expect(puzzle.optimum, inInclusiveRange(low, high));
    }
  });
}
