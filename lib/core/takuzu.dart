/// Takuzu, generator version 1.
///
/// A board is `size * size` cells: 0 empty, 1 the symbol "0", 2 the symbol "1".
/// Once published, everything in this file (generator, solver order, fallback
/// bank, rival names and costs) must keep its output: see CLAUDE.md.
library;

import 'dart:math';

import 'grid.dart';
import 'prng.dart';
import 'puzzle.dart';

/// Solving techniques, easiest first. [level] 1 is easy, 3 is hard.
enum TakuzuTechnique {
  pairs('Pairs', 1, 2000),
  sandwich('Sandwich', 1, 2500),
  balance('Count balance', 2, 3500),
  uniqueLines('Unique lines', 3, 10000),
  elimination('Balance elimination', 3, 8000);

  const TakuzuTechnique(this.label, this.level, this.rivalMs);

  final String label;
  final int level;

  /// How long an average rival takes to apply it once.
  final int rivalMs;
}

/// One step of the logic solver. Every step fills a cell.
class TakuzuStep {
  const TakuzuStep(this.technique, this.cell, this.value);

  final TakuzuTechnique technique;
  final int cell;
  final int value;
}

/// What the logic solver made of a board.
class TakuzuAnalysis {
  const TakuzuAnalysis(this.steps, this.values, this.level);

  final List<TakuzuStep> steps;

  /// The board as far as logic got.
  final List<int> values;

  /// The hardest level used.
  final int level;

  bool get solved => !values.contains(0);
}

/// Cells along each side.
int takuzuSize(Difficulty difficulty) => 6 + 2 * difficulty.index;

/// The rows of a board of [size], then its columns.
List<List<int>> _linesOf(int size) => [
  for (var r = 0; r < size; r++) [for (var c = 0; c < size; c++) r * size + c],
  for (var c = 0; c < size; c++) [for (var r = 0; r < size; r++) r * size + c],
];

final Map<int, List<List<int>>> _lines = {
  for (final size in [6, 8, 10]) size: _linesOf(size),
};

/// Whether [line] has three equal symbols in a row.
bool _triple(List<int> line) {
  for (var i = 2; i < line.length; i++) {
    if (line[i] != 0 && line[i] == line[i - 1] && line[i] == line[i - 2]) {
      return true;
    }
  }
  return false;
}

class _Solver {
  _Solver(List<int> board)
    : values = List.of(board),
      size = sqrt(board.length).round();

  final List<int> values;
  final int size;

  List<List<int>> get lines => _lines[size]!;

  /// Applies the easiest technique up to [maxLevel] that fills a cell.
  TakuzuStep? step(int maxLevel) {
    for (final technique in TakuzuTechnique.values) {
      if (technique.level > maxLevel) break;
      final found = switch (technique) {
        TakuzuTechnique.pairs => _pairs(),
        TakuzuTechnique.sandwich => _sandwich(),
        TakuzuTechnique.balance => _balance(),
        TakuzuTechnique.uniqueLines => _uniqueLines(),
        TakuzuTechnique.elimination => _elimination(),
      };
      if (found != null) {
        final (cell, value) = found;
        values[cell] = value;
        return TakuzuStep(technique, cell, value);
      }
    }
    return null;
  }

  /// Two equal neighbours: the cells on both ends hold the other symbol.
  (int, int)? _pairs() {
    for (final line in lines) {
      for (var i = 0; i + 1 < size; i++) {
        final value = values[line[i]];
        if (value == 0 || values[line[i + 1]] != value) continue;
        for (final end in [i - 1, i + 2]) {
          if (end >= 0 && end < size && values[line[end]] == 0) {
            return (line[end], 3 - value);
          }
        }
      }
    }
    return null;
  }

  /// Equal symbols one apart: the cell between holds the other.
  (int, int)? _sandwich() {
    for (final line in lines) {
      for (var i = 0; i + 2 < size; i++) {
        final value = values[line[i]];
        if (value != 0 &&
            values[line[i + 2]] == value &&
            values[line[i + 1]] == 0) {
          return (line[i + 1], 3 - value);
        }
      }
    }
    return null;
  }

  /// A line with all of one symbol: the rest holds the other.
  (int, int)? _balance() {
    for (final line in lines) {
      for (var value = 1; value <= 2; value++) {
        if (line.where((c) => values[c] == value).length != size ~/ 2) continue;
        for (final cell in line) {
          if (values[cell] == 0) return (cell, 3 - value);
        }
      }
    }
    return null;
  }

  /// Two cells left, and one way round would repeat a finished line.
  (int, int)? _uniqueLines() {
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final open = [
        for (var at = 0; at < size; at++)
          if (values[line[at]] == 0) at,
      ];
      if (open.length != 2) continue;
      // Rows are compared with rows, columns with columns.
      final from = i < size ? 0 : size;
      for (var j = from; j < from + size; j++) {
        final other = lines[j];
        if (j == i || other.any((c) => values[c] == 0)) continue;
        var same = true;
        for (var at = 0; at < size; at++) {
          if (!open.contains(at) && values[line[at]] != values[other[at]]) {
            same = false;
            break;
          }
        }
        if (same && values[other[open[0]]] != values[other[open[1]]]) {
          return (line[open[0]], 3 - values[other[open[0]]]);
        }
      }
    }
    return null;
  }

  /// A symbol that, once placed, leaves its line no way to balance without
  /// three in a row.
  (int, int)? _elimination() {
    for (final line in lines) {
      for (var at = 0; at < size; at++) {
        if (values[line[at]] != 0) continue;
        for (var value = 1; value <= 2; value++) {
          final trial = [for (final cell in line) values[cell]];
          trial[at] = value;
          if (trial.where((v) => v == value).length != size ~/ 2) continue;
          for (var k = 0; k < size; k++) {
            if (trial[k] == 0) trial[k] = 3 - value;
          }
          if (_triple(trial)) return (line[at], 3 - value);
        }
      }
    }
    return null;
  }
}

/// Solves [board] as far as techniques up to [maxLevel] go, without guessing.
/// [board] must have a solution.
TakuzuAnalysis analyseTakuzu(List<int> board, {int maxLevel = 3}) {
  final solver = _Solver(board);
  final steps = <TakuzuStep>[];
  var level = 1;
  while (true) {
    final step = solver.step(maxLevel);
    if (step == null) break;
    steps.add(step);
    if (step.technique.level > level) level = step.technique.level;
  }
  return TakuzuAnalysis(steps, solver.values, level);
}

/// The next cell logic would fill on [board], or null if it is stuck.
GridHint? takuzuHint(List<int> board) {
  final step = _Solver(board).step(3);
  return step == null
      ? null
      : GridHint(step.cell, step.value, step.technique.label);
}

/// Whether [board] is full and keeps every rule.
bool isTakuzuSolution(List<int> board) {
  final size = sqrt(board.length).round();
  final seen = [<String>{}, <String>{}]; // Rows, columns.
  for (final (i, line) in _lines[size]!.indexed) {
    final values = [for (final cell in line) board[cell]];
    if (values.where((v) => v == 1).length != size ~/ 2 ||
        values.where((v) => v == 2).length != size ~/ 2 ||
        _triple(values) ||
        !seen[i ~/ size].add(values.join())) {
      return false;
    }
  }
  return true;
}

class TakuzuPuzzle {
  const TakuzuPuzzle({
    required this.givens,
    required this.solution,
    required this.difficulty,
    required this.steps,
    this.fromBank = false,
  });

  final List<int> givens;
  final List<int> solution;
  final Difficulty difficulty;

  /// How the logic solver gets from [givens] to [solution].
  final List<TakuzuStep> steps;

  /// Whether the generator ran out of attempts and used its fallback.
  final bool fromBank;

  int get size => takuzuSize(difficulty);

  /// The hardest technique level needed: 1, 2 or 3.
  int get rating => steps.map((s) => s.technique.level).reduce(max);
}

class TakuzuV1 implements PuzzleEngine<TakuzuPuzzle, GridMove> {
  const TakuzuV1({this.maxAttempts = 60});

  /// Grids tried before falling back to the bank.
  final int maxAttempts;

  static const int rivalCount = 5;

  /// Search steps allowed while filling one grid.
  static const int _maxNodes = 20000;

  @override
  TakuzuPuzzle generate(String seed, Difficulty difficulty) {
    final random = Xoshiro128.fromSeed(seed);
    final target = difficulty.index + 1;
    final size = takuzuSize(difficulty);
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      final solution = _fullGrid(random, size);
      if (solution == null) continue;
      final givens = List<int>.of(solution);
      for (final cell in _shuffled(random, size * size)) {
        givens[cell] = 0;
        // Logic alone solving it also proves there is only one solution.
        if (!analyseTakuzu(givens, maxLevel: target).solved) {
          givens[cell] = solution[cell];
        }
      }
      final analysis = analyseTakuzu(givens);
      if (analysis.level == target) {
        return TakuzuPuzzle(
          givens: givens,
          solution: solution,
          difficulty: difficulty,
          steps: analysis.steps,
        );
      }
    }
    return _fromBank(random, difficulty);
  }

  static List<int> _shuffled(Xoshiro128 random, int length) {
    final list = List<int>.generate(length, (i) => i);
    for (var i = length - 1; i > 0; i--) {
      final j = random.nextInt(i + 1);
      final held = list[i];
      list[i] = list[j];
      list[j] = held;
    }
    return list;
  }

  static List<int>? _fullGrid(Xoshiro128 random, int size) {
    final grid = List<int>.filled(size * size, 0);
    var nodes = 0;

    bool fits(int row, int column) {
      final cell = row * size + column;
      final value = grid[cell];
      if (column > 1 && grid[cell - 1] == value && grid[cell - 2] == value) {
        return false;
      }
      if (row > 1 &&
          grid[cell - size] == value &&
          grid[cell - 2 * size] == value) {
        return false;
      }
      var inRow = 0;
      for (var c = 0; c <= column; c++) {
        if (grid[row * size + c] == value) inRow++;
      }
      var inColumn = 0;
      for (var r = 0; r <= row; r++) {
        if (grid[r * size + column] == value) inColumn++;
      }
      if (inRow > size ~/ 2 || inColumn > size ~/ 2) return false;
      // A finished row or column must differ from those before it.
      if (column == size - 1) {
        for (var r = 0; r < row; r++) {
          if (Iterable<int>.generate(
            size,
          ).every((c) => grid[r * size + c] == grid[row * size + c])) {
            return false;
          }
        }
      }
      if (row == size - 1) {
        for (var c = 0; c < column; c++) {
          if (Iterable<int>.generate(
            size,
          ).every((r) => grid[r * size + c] == grid[r * size + column])) {
            return false;
          }
        }
      }
      return true;
    }

    bool fill(int cell) {
      if (cell == size * size) return true;
      if (++nodes > _maxNodes) return false;
      final first = random.nextInt(2);
      for (var i = 0; i < 2; i++) {
        grid[cell] = 1 + (first + i) % 2;
        if (fits(cell ~/ size, cell % size) && fill(cell + 1)) return true;
      }
      grid[cell] = 0;
      return false;
    }

    return fill(0) ? grid : null;
  }

  /// Puzzles of each difficulty, from this generator.
  static const List<List<String>> bank = [
    // Easy, 6x6.
    [
      '020010001002001000100200100220010001',
      '220011001200200001000100110002110022',
      '200100002001010001001000020010120200',
      '020010100002022010000000020200200001',
    ],
    // Medium, 8x8.
    [
      '0000020200000200100000010020002000220001000000002002000000101200',
      '0000000011010100010000200000000011000022000001000101000020000020',
      '0010000002000011000000010011000020100000010001000000002120001020',
      '0000020101000020000010000100100100200000010002202000000020101001',
    ],
    // Hard, 10x10.
    [
      '0110020000010002000000000010000000000000100000002010012010200200200200000000100001000200002000000020',
      '1001200002000001100000000002000001010000020020001120000002000120000000012000200200000000200001001000',
      '0100000010220020020000000010000000200000022000101020010000000000202200020000100100000200001001021001',
      '0000110000000000011001000100202000010001000000200020200000020020010000100001000000010000000100000000',
    ],
  ];

  /// A bank puzzle turned, mirrored and with the symbols swapped at random.
  /// None of that changes the number of solutions or the techniques it takes.
  static TakuzuPuzzle _fromBank(Xoshiro128 random, Difficulty difficulty) {
    final entries = bank[difficulty.index];
    final text = entries[random.nextInt(entries.length)];
    final size = takuzuSize(difficulty);
    final transpose = random.nextInt(2) == 1;
    final flipRows = random.nextInt(2) == 1;
    final flipColumns = random.nextInt(2) == 1;
    final swap = random.nextInt(2) == 1;
    final givens = [
      for (var cell = 0; cell < size * size; cell++)
        () {
          var r = transpose ? cell % size : cell ~/ size;
          var c = transpose ? cell ~/ size : cell % size;
          if (flipRows) r = size - 1 - r;
          if (flipColumns) c = size - 1 - c;
          final value = int.parse(text[r * size + c]);
          return value == 0 || !swap ? value : 3 - value;
        }(),
    ];
    final analysis = analyseTakuzu(givens);
    return TakuzuPuzzle(
      givens: givens,
      solution: analysis.values,
      difficulty: difficulty,
      steps: analysis.steps,
      fromBank: true,
    );
  }

  @override
  bool validate(TakuzuPuzzle puzzle, List<GridMove> moves) {
    final board = List<int>.of(puzzle.givens);
    for (final move in moves) {
      if (move.action != GridAction.enter ||
          move.cell < 0 ||
          move.cell >= board.length ||
          move.value < 0 ||
          move.value > 2 ||
          puzzle.givens[move.cell] != 0) {
        return false;
      }
      board[move.cell] = move.value;
    }
    return isTakuzuSolution(board);
  }

  /// The empty cells in the order logic fills them.
  @override
  List<GridMove>? solve(TakuzuPuzzle puzzle) {
    final analysis = analyseTakuzu(puzzle.givens);
    if (!analysis.solved) return null;
    return [
      for (final step in analysis.steps) GridMove.enter(step.cell, step.value),
    ];
  }

  // Name, and time cost as a percentage of the baseline (lower is faster).
  static const _roster = [
    ('Ada', 65),
    ('Bo', 80),
    ('Cleo', 100),
    ('Dex', 125),
    ('Echo', 160),
  ];

  /// Integer arithmetic only, so every platform gets the same scoreboard.
  @override
  RivalResult simulateRival(TakuzuPuzzle puzzle, String seed, int index) {
    final (name, pace) = _roster[index];
    final random = Xoshiro128.fromSeed(seed);
    const enterMs = 1000;
    var time = 5000; // Looking over the grid.
    var moves = 0;
    var mistakes = 0;
    var hints = 0;
    for (final step in puzzle.steps) {
      final technique = step.technique;
      // Slower rivals sometimes give up on a hard step and take a hint.
      if (technique.level > 1 && random.nextInt(1000) < pace ~/ 20) {
        hints++;
        time += technique.rivalMs ~/ 2;
      } else {
        time += technique.rivalMs;
      }
      if (random.nextInt(1000) < pace ~/ 10) {
        mistakes++;
        moves++;
        time += technique.rivalMs + enterMs;
      }
      time += enterMs;
      moves++;
    }
    // Roughly bell-shaped noise between 80% and 120%.
    final noise = 80 + random.nextInt(21) + random.nextInt(21);
    return RivalResult(
      name: name,
      moves: moves,
      timeMs: time * pace ~/ 100 * noise ~/ 100,
      mistakes: mistakes,
      hints: hints,
    );
  }
}
