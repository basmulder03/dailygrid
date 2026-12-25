import 'package:dailygrid/core/crowns.dart';
import 'package:dailygrid/core/crowns_kind.dart';
import 'package:dailygrid/core/grid.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:flutter_test/flutter_test.dart';

import 'brute_crowns.dart';

const seeds = 100;

/// One solution, the stated one, needing exactly the level asked for.
void check(CrownsPuzzle puzzle, Difficulty difficulty, String reason) {
  final level = difficulty.index + 1;
  final size = crownsSize(difficulty);
  expect(puzzle.regions, hasLength(size * size), reason: reason);
  expect(puzzle.regions.toSet(), hasLength(size), reason: reason);
  final (count, solution) = bruteCrowns(puzzle.regions, size);
  expect(count, 1, reason: reason);
  expect(puzzle.solution, solution, reason: reason);
  expect(isCrownsSolution(puzzle.regions, solution!), isTrue, reason: reason);
  expect(puzzle.rating, level, reason: reason);
  expect(analyseCrowns(puzzle.regions).solved, isTrue, reason: reason);
  expect(
    analyseCrowns(puzzle.regions, maxLevel: level).solved,
    isTrue,
    reason: reason,
  );
  if (level > 1) {
    expect(
      analyseCrowns(puzzle.regions, maxLevel: level - 1).solved,
      isFalse,
      reason: reason,
    );
  }
}

void main() {
  test('the brute force solver counts', () {
    // Two columns of regions on 2x2: no way to keep crowns apart.
    expect(bruteCrowns([0, 1, 0, 1], 2).$1, 0);
    expect(bruteCrowns(List.generate(16, (i) => i % 4), 4).$1, 2);
    expect(bruteCrowns(List.generate(16, (i) => i ~/ 4), 4).$1, 2);
  });

  test('sizes', () {
    expect([for (final d in Difficulty.values) crownsSize(d)], [6, 7, 8]);
  });

  for (final difficulty in Difficulty.values) {
    test('$seeds ${difficulty.name} puzzles: unique and rated right', () {
      var fromBank = 0;
      final times = <int>[];
      for (var i = 0; i < seeds; i++) {
        final seed = 'test|$i|${difficulty.name}';
        final watch = Stopwatch()..start();
        final puzzle = const CrownsV1().generate(seed, difficulty);
        times.add(watch.elapsedMilliseconds);
        if (puzzle.fromBank) fromBank++;
        check(puzzle, difficulty, seed);
      }
      times.sort();
      final total = times.reduce((a, b) => a + b);
      // ignore: avoid_print
      print(
        'crowns ${difficulty.name}: median ${times[seeds ~/ 2]} ms, '
        'worst ${times.last} ms, total $total ms, bank $fromBank/$seeds',
      );
      expect(fromBank, 0);
      // Ceilings with room for a busy machine. A phone is several times
      // slower, and generates off the UI thread.
      expect(times.last, lessThan(4000));
      expect(total, lessThan(40000));
    });

    test('the ${difficulty.name} bank, as is and transformed', () {
      for (final text in CrownsV1.bank[difficulty.index]) {
        final regions = [for (final c in text.split('')) int.parse(c)];
        final analysis = analyseCrowns(regions);
        check(
          CrownsPuzzle(
            regions: regions,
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
        final puzzle = const CrownsV1(
          maxAttempts: 0,
        ).generate('bank|$i', difficulty);
        expect(puzzle.fromBank, isTrue);
        check(puzzle, difficulty, 'bank|$i');
        boards.add(puzzle.regions.join());
      }
      expect(boards.length, greaterThan(10));
    });
  }

  test('the three difficulties need different techniques', () {
    final used = <int>{};
    for (final difficulty in Difficulty.values) {
      final puzzle = const CrownsV1().generate('rating', difficulty);
      expect(puzzle.rating, difficulty.index + 1);
      used.add(puzzle.rating);
    }
    expect(used, {1, 2, 3});
  });

  test('determinism', () {
    for (final difficulty in Difficulty.values) {
      final a = const CrownsV1().generate('same', difficulty);
      final b = const CrownsV1().generate('same', difficulty);
      final c = const CrownsV1().generate('other', difficulty);
      expect(b.regions, a.regions);
      expect(b.solution, a.solution);
      expect(c.regions, isNot(a.regions));
    }
  });

  test('solve and validate', () {
    const engine = CrownsV1();
    final puzzle = engine.generate('solve', Difficulty.medium);
    final moves = engine.solve(puzzle)!;
    expect(moves, hasLength(puzzle.size));
    expect(engine.validate(puzzle, moves), isTrue);
    expect(engine.validate(puzzle, moves.sublist(1)), isFalse);
    expect(
      engine.validate(puzzle, [...moves, GridMove.enter(moves.first.cell, 0)]),
      isFalse,
    );
    expect(engine.validate(puzzle, [const GridMove.hint()]), isFalse);
  });

  test('hints name the next crown the logic solver places', () {
    final puzzle = const CrownsV1().generate('hint', Difficulty.hard);
    final rules = crownsKind.rules(puzzle) as dynamic;
    final first = crownsHint(puzzle.regions, List.filled(64, 0))!;
    expect(puzzle.solution[first.cell], 1);
    expect(rules.apply(const GridMove.hint()), MoveResult.hint);
    expect(rules.cells[first.cell], 1);
    // A crown in the row of another is a mistake once, and the board still
    // solves.
    final column = first.cell % 8;
    final empty = first.cell - column + (column + 1) % 8;
    expect(rules.apply(GridMove.enter(empty, 1)), MoveResult.applied);
    expect(rules.settle(), isTrue);
    expect(rules.apply(GridMove.enter(empty, 1)), MoveResult.ignored);
    expect(rules.settle(), isFalse);
    rules.apply(GridMove.enter(empty, 0));
    for (var i = 0; i < puzzle.size; i++) {
      rules.apply(const GridMove.hint());
    }
    expect(rules.solved, isTrue);
  });

  test('cache encoding checks the board', () {
    for (final difficulty in Difficulty.values) {
      final puzzle = const CrownsV1().generate('cache', difficulty);
      final json = crownsKind.encodePuzzle(puzzle);
      final back = crownsKind.decodePuzzle(json, difficulty);
      expect(back.regions, puzzle.regions);
      expect(back.solution, puzzle.solution);
      final other = Difficulty.values[(difficulty.index + 1) % 3];
      expect(() => crownsKind.decodePuzzle(json, other), throwsException);
    }
    expect(
      () => crownsKind.decodePuzzle({
        'regions': List.filled(36, 0),
        'bank': false,
      }, Difficulty.easy),
      throwsException,
    );
  });

  test('rivals are deterministic, vary and sometimes slip', () {
    var mistakes = 0;
    var hints = 0;
    var fast = 0;
    var slow = 0;
    for (var day = 0; day < 20; day++) {
      for (final difficulty in Difficulty.values) {
        final daily = Daily(
          crownsKind,
          crownsReleaseDate.addDays(day),
          difficulty,
        );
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
