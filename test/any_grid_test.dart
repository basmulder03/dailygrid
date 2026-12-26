import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/crowns.dart';
import 'package:dailygrid/core/crowns_kind.dart';
import 'package:dailygrid/core/lights_out.dart';
import 'package:dailygrid/core/lights_out_kind.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/core/sudoku.dart';
import 'package:dailygrid/core/sudoku_kind.dart';
import 'package:dailygrid/core/takuzu.dart';
import 'package:dailygrid/core/takuzu_kind.dart';
import 'package:flutter_test/flutter_test.dart';

import '../site/dart/any/any.dart';
import '../site/dart/api.dart' show handle;

/// Every daily of [kind] from 1 to 24 December 2026.
Iterable<P> _dailies<P, M>(PuzzleKind<P, M> kind) sync* {
  for (var day = 1; day <= 24; day++) {
    for (final difficulty in Difficulty.values) {
      yield Daily(kind, CalendarDate(2026, 12, day), difficulty).puzzle;
    }
  }
}

List<int> _zeros(int length) => List.filled(length, 0);

void _expectUnique(String kind, Object input, List<int> solution) {
  expect(solve(kind, input), {'status': 'unique', 'solution': solution});
}

String _status(String kind, Object input, {int budget = searchBudget}) =>
    solve(kind, input, budget: budget)['status']! as String;

Map<String, Object> _crowns(int size, int Function(int cell) region) => {
  'size': size,
  'regions': [for (var i = 0; i < size * size; i++) region(i)],
};

void main() {
  test('every past daily solves to the app\'s solution', () {
    for (final SudokuPuzzle p in _dailies(sudokuKind)) {
      _expectUnique('sudoku', {'givens': p.givens}, p.solution);
    }
    for (final TakuzuPuzzle p in _dailies(takuzuKind)) {
      _expectUnique('takuzu', {'size': p.size, 'givens': p.givens}, p.solution);
    }
    for (final CrownsPuzzle p in _dailies(crownsKind)) {
      _expectUnique('crowns', {
        'size': p.size,
        'regions': p.regions,
      }, p.solution);
    }
    for (final LightsOutPuzzle p in _dailies(lightsOutKind)) {
      final presses = cellsOf(minimalPresses(p.board)!);
      _expectUnique(
        'lightsout',
        {
          'board': [for (var i = 0; i < 25; i++) p.board >> i & 1],
        },
        [for (var i = 0; i < 25; i++) presses.contains(i) ? 1 : 0],
      );
    }
  });

  test('an empty grid has more than one solution, found quickly', () {
    final watch = Stopwatch()..start();
    expect(_status('sudoku', {'givens': _zeros(81)}), 'multiple');
    for (final size in [6, 8, 10]) {
      final input = {'size': size, 'givens': _zeros(size * size)};
      expect(_status('takuzu', input), 'multiple');
    }
    // Regions as rows: any crowns that do not touch.
    for (final size in [6, 7, 8]) {
      expect(_status('crowns', _crowns(size, (c) => c ~/ size)), 'multiple');
    }
    expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
  });

  test('a board the rules allow but nothing completes has no solution', () {
    // The first cell's row and box hold 2 to 8, its column 9 and 1.
    final sudoku = _zeros(81)
      ..setAll(1, [2, 3, 4, 5, 6, 7, 8])
      ..[36] = 9
      ..[45] = 1;
    expect(_status('sudoku', {'givens': sudoku}), 'none');
    // The third cell of the first row must be 2, and its column says 1.
    final takuzu = _zeros(36)
      ..setAll(0, [1, 1])
      ..[8] = 2
      ..[14] = 2;
    expect(_status('takuzu', {'size': 6, 'givens': takuzu}), 'none');
    // Two regions inside the first row.
    final crowns = _crowns(6, (c) => c < 3 ? 0 : (c < 6 ? 1 : 2 + c % 4));
    expect(_status('crowns', crowns), 'none');
    // One light in the corner cannot be put out.
    expect(_status('lightsout', {'board': _zeros(25)..[0] = 1}), 'none');
  });

  test('what is no puzzle, or breaks a rule, is invalid', () {
    for (final (kind, input) in <(String, Object?)>[
      ('sudoku', null),
      ('sudoku', {'givens': _zeros(80)}),
      ('sudoku', {'givens': _zeros(81)..[0] = 10}),
      (
        'sudoku',
        {
          'givens': _zeros(81)..setAll(0, [5, 5]),
        },
      ),
      ('takuzu', {'size': 4, 'givens': _zeros(16)}),
      (
        'takuzu',
        {
          'size': 6,
          'givens': _zeros(36)..setAll(0, [1, 1, 1]),
        },
      ),
      ('crowns', _crowns(5, (c) => c % 5)),
      ('crowns', _crowns(6, (c) => c % 5)),
      ('lightsout', {'board': _zeros(25)..[3] = 2}),
    ]) {
      expect(_status(kind, input ?? 'x'), 'invalid', reason: '$kind $input');
    }
  });

  test('a search out of budget claims nothing', () {
    expect(solve('sudoku', {'givens': _zeros(81)}, budget: 1), {
      'status': 'gaveUp',
      'solution': null,
    });
  });

  test('conflicts are the cells that break a rule', () {
    final givens = {'givens': _zeros(81)..[0] = 5};
    expect(conflicts('sudoku', givens, null), isEmpty);
    expect(conflicts('sudoku', givens, _zeros(81)..[8] = 5), [0, 8]);
    final takuzu = {
      'size': 6,
      'givens': _zeros(36)..setAll(0, [1, 1]),
    };
    expect(conflicts('takuzu', takuzu, _zeros(36)..[2] = 1), [0, 1, 2]);
    final crowns = _crowns(6, (c) => c ~/ 6);
    expect(conflicts('crowns', crowns, _zeros(36)..setAll(0, [1])), isEmpty);
    expect(
      conflicts(
        'crowns',
        crowns,
        _zeros(36)
          ..[0] = 1
          ..[7] = 1,
      ),
      [0, 7],
    );
    expect(conflicts('lightsout', {'board': _zeros(25)}, null), isEmpty);
  });

  test('the engine answers solve and conflicts', () {
    final input = {
      'givens': _zeros(81)..setAll(0, [5, 5]),
    };
    Map<String, Object?> ask(String op, String kind) =>
        handle({'id': 3, 'op': op, 'kind': kind, 'input': input});
    expect(ask('solve', 'sudoku'), {
      'id': 3,
      'ok': {'status': 'invalid', 'solution': null},
    });
    expect(ask('conflicts', 'sudoku'), {
      'id': 3,
      'ok': [0, 1],
    });
    expect(ask('solve', 'chess')['error'], isNotNull);
  });
}
