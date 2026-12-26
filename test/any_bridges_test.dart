import 'dart:math';

import 'package:dailygrid/core/bridges.dart';
import 'package:dailygrid/core/bridges_kind.dart';
import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:flutter_test/flutter_test.dart';

import '../site/dart/any/any.dart';
import 'brute_bridges.dart';

Map<String, Object> _input(int size, List<int> islands, List<int> numbers) => {
  'size': size,
  'islands': islands,
  'numbers': numbers,
};

void main() {
  test('every past daily solves to the app\'s solution', () {
    for (var day = 1; day <= 24; day++) {
      for (final difficulty in Difficulty.values) {
        final date = CalendarDate(2026, 12, day);
        final BridgesPuzzle p = Daily(bridgesKind, date, difficulty).puzzle;
        final answer = solve(
          'bridges',
          _input(p.size, p.map.cells, p.map.numbers),
        );
        expect(answer['status'], 'unique', reason: '$date $difficulty');
        expect(answer['solution'], p.solution, reason: '$date $difficulty');
      }
    }
  });

  test('agrees with brute force on small random boards', () {
    final random = Random(15);
    final seen = <Object?>{};
    for (var round = 0; round < 1500; round++) {
      final cells = (List.generate(
        16,
        (i) => i,
      )..shuffle(random)).take(2 + random.nextInt(5)).toList()..sort();
      final numbers = [for (final _ in cells) 1 + random.nextInt(4)];
      final answer = solve('bridges', _input(4, cells, numbers));
      final (count, first) = bruteBridges(4, cells, numbers);
      expect(
        answer['status'],
        ['none', 'unique', 'multiple'][count],
        reason: '$cells $numbers',
      );
      seen.add(answer['status']);
      if (count == 1) {
        final edges = answer['edges']! as List<List<int>>;
        final solution = answer['solution']! as List<int>;
        for (var e = 0; e < edges.length; e++) {
          expect(solution[e], first![(edges[e][0], edges[e][1])]);
        }
      }
    }
    expect(seen, {'none', 'unique', 'multiple'});
  });

  test('invalid input, a small budget and a full grid', () {
    for (final input in [
      _input(11, [0, 2], [1, 1]),
      _input(5, [2, 0], [1, 1]),
      _input(5, [0, 0], [1, 1]),
      _input(5, [0, 2], [1, 9]),
      _input(5, [], []),
    ]) {
      expect(solve('bridges', input)['status'], 'invalid', reason: '$input');
    }
    final all = List.generate(100, (i) => i);
    final full = _input(10, all, List.filled(100, 3));
    expect(solve('bridges', full, budget: 1)['status'], 'gaveUp');
    final watch = Stopwatch()..start();
    expect(solve('bridges', full)['status'], isNot('invalid'));
    expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
  });

  test('conflicts are the lines that break a rule', () {
    // A plus: the two lines cross in the middle.
    final plus = _input(3, [1, 3, 5, 7], [1, 1, 1, 1]);
    expect(conflicts('bridges', plus, [1, 1]), [0, 1]);
    // Two 1s joined are cut off from the others.
    expect(conflicts('bridges', plus, [1, 0]), [0]);
    final row = _input(5, [0, 2, 4], [1, 2, 1]);
    expect(conflicts('bridges', row, [2, 0]), [0]);
    expect(conflicts('bridges', row, [1, 1]), isEmpty);
  });
}
