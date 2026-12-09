import 'package:dailygrid/core/bridges.dart';
import 'package:dailygrid/core/bridges_kind.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:flutter_test/flutter_test.dart';

import 'brute_bridges.dart';

const seeds = 100;

/// One solution, the stated one, needing exactly the level asked for.
void check(BridgesPuzzle puzzle, Difficulty difficulty, String reason) {
  final level = difficulty.index + 1;
  final map = puzzle.map;
  expect(map.size, bridgesSize(difficulty), reason: reason);
  // Never two islands side by side: there is always a gap to tap.
  for (final cell in map.cells) {
    if (cell % map.size < map.size - 1) {
      expect(map.cells, isNot(contains(cell + 1)), reason: reason);
    }
    expect(map.cells, isNot(contains(cell + map.size)), reason: reason);
  }
  final (count, solution) = bruteBridges(map.size, map.cells, map.numbers);
  expect(count, 1, reason: reason);
  expect(
    {
      for (var e = 0; e < map.edges.length; e++)
        map.edges[e]: puzzle.solution[e],
    },
    solution,
    reason: reason,
  );
  expect(isBridgesSolution(map, puzzle.solution), isTrue, reason: reason);
  expect(puzzle.rating, level, reason: reason);
  expect(analyseBridges(map, maxLevel: level).solved, isTrue, reason: reason);
  if (level > 1) {
    expect(
      analyseBridges(map, maxLevel: level - 1).solved,
      isFalse,
      reason: reason,
    );
  }
}

/// The first line whose bridges in the solution pass [test].
int _edge(BridgesPuzzle p, bool Function(int count) test) =>
    p.solution.indexWhere(test);

void main() {
  test('the brute force solver counts', () {
    // Four 2s in a square: a ring of single bridges only (doubles split it).
    expect(bruteBridges(3, [0, 2, 6, 8], [2, 2, 2, 2]).$1, 1);
    // Four 3s: two ways round.
    expect(bruteBridges(3, [0, 2, 6, 8], [3, 3, 3, 3]).$1, 2);
    expect(bruteBridges(3, [0, 2], [1, 2]).$1, 0);
    expect(countBridgesSolutions(bridgesMapOf('3.3...3.3')), 2);
    expect(countBridgesSolutions(bridgesMapOf('2.2...2.2')), 1);
  });

  test('lines and crossings', () {
    // A plus: left and right islands, top and bottom ones.
    final plus = bridgesMapOf('.1.1.1.1.');
    expect(plus.edges, hasLength(2));
    expect(plus.crossing, [
      [1],
      [0],
    ]);
  });

  for (final difficulty in Difficulty.values) {
    test('$seeds ${difficulty.name} puzzles: unique and rated right', () {
      var fromBank = 0;
      final times = <int>[];
      for (var i = 0; i < seeds; i++) {
        final seed = 'test|$i|${difficulty.name}';
        final watch = Stopwatch()..start();
        final puzzle = const BridgesV1().generate(seed, difficulty);
        times.add(watch.elapsedMilliseconds);
        if (puzzle.fromBank) fromBank++;
        check(puzzle, difficulty, seed);
      }
      times.sort();
      final total = times.reduce((a, b) => a + b);
      // ignore: avoid_print
      print(
        'bridges ${difficulty.name}: median ${times[seeds ~/ 2]} ms, '
        'worst ${times.last} ms, total $total ms, bank $fromBank/$seeds',
      );
      expect(fromBank, 0);
      // Ceilings with room for a busy machine. A phone is several times
      // slower, and generates off the UI thread.
      expect(times.last, lessThan(2000));
      expect(total, lessThan(20000));
    });

    test('the same seed gives the same ${difficulty.name} puzzle', () {
      final a = const BridgesV1().generate('same', difficulty);
      final b = const BridgesV1().generate('same', difficulty);
      expect(b.picture, a.picture);
      expect(b.solution, a.solution);
      expect(
        const BridgesV1().generate('other', difficulty).picture,
        isNot(a.picture),
      );
    });

    test('the ${difficulty.name} bank, as is and transformed', () {
      expect(BridgesV1.bank[difficulty.index], isNotEmpty);
      for (final picture in BridgesV1.bank[difficulty.index]) {
        final map = bridgesMapOf(picture);
        final analysis = analyseBridges(map);
        check(
          BridgesPuzzle(
            map: map,
            solution: analysis.board,
            difficulty: difficulty,
            steps: analysis.steps,
          ),
          difficulty,
          picture,
        );
      }
      for (var i = 0; i < 30; i++) {
        final puzzle = const BridgesV1(
          maxAttempts: 0,
        ).generate('bank|$i', difficulty);
        expect(puzzle.fromBank, isTrue);
        check(puzzle, difficulty, 'bank $i');
      }
    });

    test('${difficulty.name}: solve, validate and the cache', () {
      const engine = BridgesV1();
      final puzzle = engine.generate('cache', difficulty);
      final moves = engine.solve(puzzle)!;
      expect(engine.validate(puzzle, moves), isTrue);
      // The last move on a line is its final count, so without it the board is short.
      expect(
        engine.validate(puzzle, moves.sublist(0, moves.length - 1)),
        isFalse,
      );
      expect(engine.validate(puzzle, [const BridgeMove(-1, 1)]), isFalse);
      final json = bridgesKind.encodePuzzle(puzzle);
      final back = bridgesKind.decodePuzzle(json, difficulty);
      expect(back.picture, puzzle.picture);
      expect(back.solution, puzzle.solution);
      final other = Difficulty.values[(difficulty.index + 1) % 3];
      expect(
        () => bridgesKind.decodePuzzle(json, other),
        throwsFormatException,
      );
      for (final picture in [
        '.' * puzzle.picture.length,
        '9${puzzle.picture.substring(1)}',
        'x' * puzzle.picture.length,
      ]) {
        expect(
          () => bridgesKind.decodePuzzle({
            'picture': picture,
            'bank': false,
          }, difficulty),
          throwsFormatException,
        );
      }
    });
  }

  final puzzle = const BridgesV1().generate('rules', Difficulty.medium);

  test('moves: absolute counts, mistakes once per line and count', () {
    final rules = BridgesRules(puzzle);
    final none = _edge(puzzle, (n) => n == 0);
    expect(rules.apply(BridgeMove(none, 0)), MoveResult.ignored);
    expect(rules.apply(BridgeMove(none, 3)), MoveResult.ignored);
    expect(rules.apply(BridgeMove(none, -1)), MoveResult.ignored);
    expect(
      rules.apply(BridgeMove(puzzle.solution.length, 1)),
      MoveResult.ignored,
    );
    expect(rules.apply(BridgeMove(none, 1)), MoveResult.mistake);
    expect(rules.apply(BridgeMove(none, 2)), MoveResult.mistake);
    expect(rules.apply(BridgeMove(none, 1)), MoveResult.applied);
    expect(rules.apply(BridgeMove(none, 0)), MoveResult.applied);
    expect(rules.apply(BridgeMove(none, 1)), MoveResult.applied);
    // Fewer bridges than the solution is no mistake.
    final two = _edge(puzzle, (n) => n == 2);
    final fresh = BridgesRules(puzzle);
    expect(fresh.apply(BridgeMove(two, 1)), MoveResult.applied);
  });

  test('a bridge cannot cross another', () {
    var tried = false;
    for (var seed = 0; !tried; seed++) {
      final p = const BridgesV1().generate('cross|$seed', Difficulty.hard);
      final e = p.map.crossing.indexWhere((c) => c.isNotEmpty);
      if (e < 0) continue;
      tried = true;
      final rules = BridgesRules(p);
      rules.apply(BridgeMove(e, 1));
      final over = p.map.crossing[e].first;
      expect(rules.apply(BridgeMove(over, 1)), MoveResult.ignored);
      expect(rules.bridges[over], 0);
    }
  });

  test('undo, hint floor and restart', () {
    final rules = BridgesRules(puzzle);
    final hint = rules.explainHint()!;
    final e = hint.args['edge']! as int;
    final atLeast = hint.args['atLeast']! as int;
    final other = _edge(puzzle, (n) => n == 0);
    expect(rules.canUndo, isFalse);
    rules.apply(BridgeMove(other, 1));
    expect(rules.undo(), isTrue);
    expect(rules.bridges[other], 0);
    expect(rules.undo(), isFalse);

    expect(rules.fillHint(hint), MoveResult.applied);
    expect(rules.fillHint(hint), MoveResult.ignored);
    expect(rules.bridges[e], atLeast);
    expect(rules.floors[e], atLeast);
    expect(rules.canUndo, isFalse);
    expect(rules.apply(BridgeMove(e, 0)), MoveResult.ignored);
    rules.restart();
    expect(rules.bridges[e], atLeast);
    expect(rules.bridges.where((n) => n > 0), hasLength(1));
  });

  test('solving it', () {
    final rules = BridgesRules(puzzle);
    for (final move in const BridgesV1().solve(puzzle)!) {
      expect(rules.apply(move), MoveResult.applied);
    }
    expect(rules.solved, isTrue);
    expect(rules.explainHint(), isNull);
  });

  test('a save comes back; anything else is refused', () {
    final rules = BridgesRules(puzzle);
    final wrong = _edge(puzzle, (n) => n == 0);
    rules.apply(BridgeMove(wrong, 1));
    rules.apply(BridgeMove(wrong, 0));
    rules.fillHint(rules.explainHint()!);
    final saved = rules.encode();
    final again = BridgesRules(puzzle)
      ..restore(bridgesKind.decodeBoard(saved.board, saved.history));
    expect(again.encode().board, saved.board);
    expect(again.encode().history, saved.history);
    // The mistake was counted already.
    expect(again.apply(BridgeMove(wrong, 1)), isNot(MoveResult.mistake));

    final board = saved.board as Map<String, Object>;
    final n = puzzle.solution.length;
    for (final bad in <Object?>[
      null,
      'board',
      {...board, 'bridges': List.filled(n, 3)},
      {...board, 'floors': <int>[]},
      {
        ...board,
        'wrong': [n * 4],
      },
      {
        ...board,
        'wrong': ['1'],
      },
    ]) {
      expect(
        () => bridgesKind.decodeBoard(bad, saved.history),
        throwsFormatException,
        reason: '$bad',
      );
    }
    for (final history in <Object?>[
      null,
      [1],
      [
        [0],
      ],
      [
        [n, 0],
      ],
      [
        [0, 3],
      ],
    ]) {
      expect(
        () => bridgesKind.decodeBoard(board, history),
        throwsFormatException,
        reason: '$history',
      );
    }
    // Well formed, but not of this puzzle.
    for (final other in [
      SavedBoard({
        'bridges': <int>[0],
        'floors': <int>[0],
        'wrong': <int>[],
      }, const []),
      SavedBoard({
        'bridges': List.of(puzzle.solution),
        'floors': List.filled(n, 0),
        'wrong': <int>[],
      }, const []),
      SavedBoard({
        'bridges': List.filled(n, 0),
        'floors': List.filled(n, 0)..[wrong] = 1,
        'wrong': <int>[],
      }, const []),
    ]) {
      final target = BridgesRules(puzzle);
      expect(() => target.restore(other), throwsFormatException);
      expect(target.bridges.every((v) => v == 0), isTrue);
    }
  });

  test('rivals are deterministic, labelled by name and vary', () {
    var mistakes = 0;
    var hints = 0;
    var fast = 0;
    var slow = 0;
    for (var day = 0; day < 20; day++) {
      for (final difficulty in Difficulty.values) {
        final daily = Daily(
          bridgesKind,
          bridgesReleaseDate.addDays(day),
          difficulty,
        );
        final rivals = daily.rivals();
        final again = daily.rivals();
        expect(rivals, hasLength(5));
        for (var i = 0; i < rivals.length; i++) {
          expect(again[i].timeMs, rivals[i].timeMs);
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
