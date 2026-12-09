import 'package:dailygrid/core/grid.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/core/takuzu.dart';
import 'package:dailygrid/core/takuzu_kind.dart';
import 'package:flutter_test/flutter_test.dart';

import 'brute_takuzu.dart';

const seeds = 100;

/// One solution, the stated one, needing exactly the level asked for.
void check(TakuzuPuzzle puzzle, Difficulty difficulty, String reason) {
  final level = difficulty.index + 1;
  final (count, solution) = bruteTakuzu(puzzle.givens, puzzle.size);
  expect(count, 1, reason: reason);
  expect(puzzle.solution, solution, reason: reason);
  expect(puzzle.rating, level, reason: reason);
  expect(analyseTakuzu(puzzle.givens).solved, isTrue, reason: reason);
  expect(
    analyseTakuzu(puzzle.givens, maxLevel: level).solved,
    isTrue,
    reason: reason,
  );
  if (level > 1) {
    expect(
      analyseTakuzu(puzzle.givens, maxLevel: level - 1).solved,
      isFalse,
      reason: reason,
    );
  }
}

void main() {
  test('the brute force solver counts', () {
    expect(bruteTakuzu(List.filled(36, 0), 6).$1, 2);
    expect(bruteTakuzu([1, 1, 1, ...List.filled(33, 0)], 6).$1, 0);
  });

  for (final difficulty in Difficulty.values) {
    test('$seeds ${difficulty.name} puzzles: unique and rated right', () {
      var fromBank = 0;
      final times = <int>[];
      for (var i = 0; i < seeds; i++) {
        final seed = 'test|$i|${difficulty.name}';
        final watch = Stopwatch()..start();
        final puzzle = const TakuzuV1().generate(seed, difficulty);
        times.add(watch.elapsedMilliseconds);
        if (puzzle.fromBank) fromBank++;
        check(puzzle, difficulty, seed);
      }
      times.sort();
      final total = times.reduce((a, b) => a + b);
      // ignore: avoid_print
      print(
        'takuzu ${difficulty.name}: median ${times[seeds ~/ 2]} ms, '
        'worst ${times.last} ms, total $total ms, bank $fromBank/$seeds',
      );
      expect(fromBank, lessThanOrEqualTo(1));
      // Ceilings with room for a busy machine. A phone is several times
      // slower, and generates off the UI thread.
      expect(times.last, lessThan(4000));
      expect(total, lessThan(40000));
    });

    test('the ${difficulty.name} bank, as is and transformed', () {
      for (final text in TakuzuV1.bank[difficulty.index]) {
        final givens = [for (final c in text.split('')) int.parse(c)];
        final analysis = analyseTakuzu(givens);
        check(
          TakuzuPuzzle(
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
        final puzzle = const TakuzuV1(
          maxAttempts: 0,
        ).generate('bank|$i', difficulty);
        expect(puzzle.fromBank, isTrue);
        check(puzzle, difficulty, 'bank|$i');
        boards.add(puzzle.givens.join());
      }
      // Four puzzles with sixteen symmetries each: most turn up.
      expect(boards.length, greaterThan(40));
    });
  }

  test('solve and validate', () {
    const engine = TakuzuV1();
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
        final daily = Daily(takuzuKind, launchDate.addDays(day), difficulty);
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
