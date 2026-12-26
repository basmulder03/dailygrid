/// Typed-in Sudoku, Takuzu, Crowns and Lights Out.
library;

import 'package:dailygrid/core/crowns_explain.dart';
import 'package:dailygrid/core/lights_out.dart';
import 'package:dailygrid/core/sudoku_explain.dart';
import 'package:dailygrid/core/takuzu_explain.dart';

import 'puzzle.dart';
import 'search.dart';

/// The cells of [board] that clash with another, by the app's own rules.
List<int> _clashing(List<int> board, List<int> Function(int cell) clashes) {
  final out = <int>{};
  for (var cell = 0; cell < board.length; cell++) {
    if (board[cell] == 0) continue;
    final others = clashes(cell);
    if (others.isNotEmpty) out.addAll([cell, ...others]);
  }
  return out.toList()..sort();
}

/// [givens] with the player's [board] in the empty cells.
List<int> _merged(List<int> givens, Object? board, int symbols) {
  if (board == null) return givens;
  final entered = ints(board, givens.length, 0, symbols);
  return [
    for (var i = 0; i < givens.length; i++)
      givens[i] != 0 ? givens[i] : entered[i],
  ];
}

class AnySudoku extends AnyPuzzle {
  AnySudoku(Map<Object?, Object?> input)
    : givens = ints(input['givens'], 81, 0, 9);

  final List<int> givens;

  static final List<List<int>> _units = [
    for (var i = 0; i < 9; i++) ...[
      [for (var j = 0; j < 9; j++) i * 9 + j],
      [for (var j = 0; j < 9; j++) j * 9 + i],
      [
        for (var j = 0; j < 9; j++)
          (i ~/ 3 * 3 + j ~/ 3) * 9 + i % 3 * 3 + j % 3,
      ],
    ],
  ];

  @override
  List<int> conflicts(Object? board) {
    final cells = _merged(givens, board, 9);
    return _clashing(cells, (cell) => sudokuClashes(cells, cell));
  }

  /// Naked and hidden singles, until neither gets anywhere.
  static bool _narrow(List<int> d) {
    var changed = true;
    while (changed) {
      changed = false;
      for (final unit in _units) {
        var placed = 0;
        var once = 0;
        var more = 0;
        for (final cell in unit) {
          final mask = d[cell];
          if (mask & (mask - 1) == 0) {
            if (mask == 0 || placed & mask != 0) return false;
            placed |= mask;
          }
          more |= once & mask;
          once |= mask;
        }
        if (once != 0x3fe) return false;
        for (final cell in unit) {
          var mask = d[cell];
          if (mask & (mask - 1) == 0) continue;
          mask &= ~placed;
          // A digit with no other place in the unit.
          final only = mask & ~more;
          if (only != 0) mask = only;
          if (mask == d[cell]) continue;
          if (mask == 0 || only & (only - 1) != 0) return false;
          d[cell] = mask;
          if (mask & (mask - 1) == 0) placed |= mask;
          changed = true;
        }
      }
    }
    return true;
  }

  @override
  Map<String, Object?> solve(Budget budget) => solved(
    search([for (final v in givens) v == 0 ? 0x3fe : 1 << v], _narrow, budget),
  );
}

class AnyTakuzu extends AnyPuzzle {
  factory AnyTakuzu(Map<Object?, Object?> input) {
    final size = input['size'];
    if (size != 6 && size != 8 && size != 10) {
      throw const FormatException('not a Takuzu size');
    }
    final n = size as int;
    return AnyTakuzu._(n, ints(input['givens'], n * n, 0, 2));
  }

  AnyTakuzu._(this.size, this.givens)
    // Every line the rules allow, as the domain bit of each of its cells.
    : _patterns = [
        for (var bits = 0; bits < 1 << size; bits++)
          [for (var i = 0; i < size; i++) 2 << (bits >> i & 1)],
      ]..removeWhere((line) => !_allowed(line));

  final int size;
  final List<int> givens;
  final List<List<int>> _patterns;

  static bool _allowed(List<int> line) {
    for (var i = 2; i < line.length; i++) {
      if (line[i] == line[i - 1] && line[i] == line[i - 2]) return false;
    }
    return line.where((v) => v == 2).length == line.length ~/ 2;
  }

  @override
  List<int> conflicts(Object? board) {
    final cells = _merged(givens, board, 2);
    return _clashing(cells, (cell) => takuzuClashes(cells, cell));
  }

  /// Keeps what some allowed line still has, leaving out lines already used.
  bool _narrow(List<int> d) {
    var changed = true;
    while (changed) {
      changed = false;
      for (var line = 0; line < 2 * size; line++) {
        final rows = line < size;
        int cell(int l, int i) => rows ? l * size + i : i * size + l % size;
        final used = <String>{
          for (var l = rows ? 0 : size; l < (rows ? size : 2 * size); l++)
            if (l != line &&
                Iterable<int>.generate(size).every((i) => d[cell(l, i)] != 6))
              [for (var i = 0; i < size; i++) d[cell(l, i)]].join(),
        };
        final union = List.filled(size, 0);
        for (final pattern in _patterns) {
          var fits = true;
          for (var i = 0; fits && i < size; i++) {
            fits = d[cell(line, i)] & pattern[i] != 0;
          }
          if (!fits || used.contains(pattern.join())) continue;
          for (var i = 0; i < size; i++) {
            union[i] |= pattern[i];
          }
        }
        for (var i = 0; i < size; i++) {
          final mask = d[cell(line, i)] & union[i];
          if (mask == 0) return false;
          if (mask != d[cell(line, i)]) {
            d[cell(line, i)] = mask;
            changed = true;
          }
        }
      }
    }
    return true;
  }

  @override
  Map<String, Object?> solve(Budget budget) => solved(
    search([for (final v in givens) v == 0 ? 6 : 1 << v], _narrow, budget),
  );
}

class AnyCrowns extends AnyPuzzle {
  factory AnyCrowns(Map<Object?, Object?> input) {
    final size = input['size'];
    if (size is! int || size < 6 || size > 8) {
      throw const FormatException('not a Crowns size');
    }
    final regions = ints(input['regions'], size * size, 0, size - 1);
    if (regions.toSet().length != size) {
      throw const FormatException('a region is missing');
    }
    return AnyCrowns._(size, regions);
  }

  AnyCrowns._(this.size, this.regions);

  final int size;
  final List<int> regions;

  @override
  List<int> conflicts(Object? board) {
    if (board == null) return [];
    final cells = ints(board, regions.length, 0, 1);
    return _clashing(cells, (cell) => crownsClashes(regions, cells, cell));
  }

  /// One crown in every row, column and region; at most one of two that touch.
  @override
  Map<String, Object?> solve(Budget budget) {
    final all = Iterable<int>.generate(regions.length);
    final sums = <Sum>[
      for (var u = 0; u < size; u++)
        for (final unit in [
          all.where((c) => c ~/ size == u),
          all.where((c) => c % size == u),
          all.where((c) => regions[c] == u),
        ])
          (cells: unit.toList(), least: 1, most: 1),
      for (final a in all)
        for (final b in all)
          if (a < b &&
              (a ~/ size - b ~/ size).abs() <= 1 &&
              (a % size - b % size).abs() <= 1)
            (cells: [a, b], least: 0, most: 1),
    ];
    return solved(
      search(
        List.filled(regions.length, 3),
        (d) => narrowSums(sums, d),
        budget,
      ),
    );
  }
}

/// The solution is the presses of the app's shortest one, 1 per light to
/// press. Every solvable board has longer ones too.
class AnyLightsOut extends AnyPuzzle {
  AnyLightsOut(Map<Object?, Object?> input)
    : lights = ints(input['board'], lightsOutCells, 0, 1);

  final List<int> lights;

  /// Lights Out has no rule an entry could break.
  @override
  List<int> conflicts(Object? board) => [];

  @override
  Map<String, Object?> solve(Budget budget) {
    var mask = 0;
    for (var i = 0; i < lightsOutCells; i++) {
      mask |= lights[i] << i;
    }
    final presses = minimalPresses(mask);
    return presses == null
        ? answer('none')
        : answer('unique', [
            for (var i = 0; i < lightsOutCells; i++) presses >> i & 1,
          ]);
  }
}
