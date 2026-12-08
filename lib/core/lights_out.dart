/// Lights Out on 5x5, generator version 1.
///
/// A board is a 25-bit mask of lit cells, bit `row * 5 + column`. A move is a
/// cell index. Once published, [LightsOutV1] must keep its output: see CLAUDE.md.
library;

import 'prng.dart';
import 'puzzle.dart';

const int lightsOutSize = 5;
const int lightsOutCells = lightsOutSize * lightsOutSize;

/// The lights toggled by pressing [cell]: itself and its orthogonal neighbours.
int toggleMask(int cell) {
  final row = cell ~/ lightsOutSize;
  final column = cell % lightsOutSize;
  var mask = 1 << cell;
  if (row > 0) mask |= 1 << (cell - lightsOutSize);
  if (row < lightsOutSize - 1) mask |= 1 << (cell + lightsOutSize);
  if (column > 0) mask |= 1 << (cell - 1);
  if (column < lightsOutSize - 1) mask |= 1 << (cell + 1);
  return mask;
}

int bitCount(int mask) {
  var count = 0;
  for (var rest = mask; rest != 0; rest &= rest - 1) {
    count++;
  }
  return count;
}

List<int> cellsOf(int mask) => [
  for (var i = 0; i < lightsOutCells; i++)
    if (mask & (1 << i) != 0) i,
];

/// The smallest set of presses (as a mask) that clears [board], or null if no set
/// does. Gaussian elimination over GF(2), then the minimum over the null space.
int? minimalPresses(int board) {
  // Row i: which presses toggle cell i, with the cell's state in bit 25.
  final rows = [
    for (var i = 0; i < lightsOutCells; i++)
      toggleMask(i) | (((board >> i) & 1) << lightsOutCells),
  ];
  final pivots = <int>[]; // pivots[r] is the pivot column of rows[r].
  final free = <int>[];
  for (var column = 0; column < lightsOutCells; column++) {
    final rank = pivots.length;
    var found = rank;
    while (found < lightsOutCells && rows[found] & (1 << column) == 0) {
      found++;
    }
    if (found == lightsOutCells) {
      free.add(column);
      continue;
    }
    final pivotRow = rows[found];
    rows[found] = rows[rank];
    rows[rank] = pivotRow;
    for (var r = 0; r < lightsOutCells; r++) {
      if (r != rank && rows[r] & (1 << column) != 0) rows[r] ^= pivotRow;
    }
    pivots.add(column);
  }
  for (var r = pivots.length; r < lightsOutCells; r++) {
    if (rows[r] & (1 << lightsOutCells) != 0) return null;
  }

  int? best;
  // Every choice of the free variables gives one solution.
  for (var choice = 0; choice < (1 << free.length); choice++) {
    var presses = 0;
    for (var f = 0; f < free.length; f++) {
      if (choice & (1 << f) != 0) presses |= 1 << free[f];
    }
    final freePresses = presses;
    for (var r = 0; r < pivots.length; r++) {
      final value =
          ((rows[r] >> lightsOutCells) & 1) ^
          (bitCount(rows[r] & freePresses) & 1);
      if (value == 1) presses |= 1 << pivots[r];
    }
    if (best == null || bitCount(presses) < bitCount(best)) best = presses;
  }
  return best;
}

int applyPresses(int board, Iterable<int> cells) =>
    cells.fold(board, (state, cell) => state ^ toggleMask(cell));

class LightsOutPuzzle {
  const LightsOutPuzzle({
    required this.board,
    required this.optimum,
    required this.difficulty,
  });

  final int board;

  /// The fewest presses that solve [board].
  final int optimum;
  final Difficulty difficulty;
}

class LightsOutV1 implements PuzzleEngine<LightsOutPuzzle, int> {
  const LightsOutV1({this.maxAttempts = 100000});

  /// Draws before falling back to a fixed in-band board.
  final int maxAttempts;

  static const int rivalCount = 5;

  /// Inclusive range of optima per difficulty.
  static (int, int) band(Difficulty difficulty) => switch (difficulty) {
    Difficulty.easy => (4, 6),
    Difficulty.medium => (8, 10),
    Difficulty.hard => (12, 14),
  };

  /// Optimal press sets, only used if [maxAttempts] draws all fail.
  static int _fallback(Difficulty difficulty) => switch (difficulty) {
    Difficulty.easy => _maskOf(const [0, 6, 12, 18]),
    Difficulty.medium => _maskOf(const [0, 2, 4, 6, 8, 10, 12, 14]),
    Difficulty.hard => _maskOf(const [
      0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, //
    ]),
  };

  static int _maskOf(List<int> cells) =>
      cells.fold(0, (mask, cell) => mask | (1 << cell));

  @override
  LightsOutPuzzle generate(String seed, Difficulty difficulty) {
    final random = Xoshiro128.fromSeed(seed);
    final (low, high) = band(difficulty);
    final k = low + random.nextInt(high - low + 1);
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      // k distinct cells: a partial Fisher-Yates shuffle.
      final cells = List<int>.generate(lightsOutCells, (i) => i);
      var board = 0;
      for (var i = 0; i < k; i++) {
        final j = i + random.nextInt(lightsOutCells - i);
        final cell = cells[j];
        cells[j] = cells[i];
        board ^= toggleMask(cell);
      }
      if (bitCount(minimalPresses(board)!) == k) {
        return LightsOutPuzzle(
          board: board,
          optimum: k,
          difficulty: difficulty,
        );
      }
    }
    final board = applyPresses(0, cellsOf(_fallback(difficulty)));
    return LightsOutPuzzle(
      board: board,
      optimum: bitCount(minimalPresses(board)!),
      difficulty: difficulty,
    );
  }

  @override
  bool validate(LightsOutPuzzle puzzle, List<int> moves) =>
      moves.every((cell) => cell >= 0 && cell < lightsOutCells) &&
      applyPresses(puzzle.board, moves) == 0;

  @override
  List<int>? solve(LightsOutPuzzle puzzle) {
    final presses = minimalPresses(puzzle.board);
    return presses == null ? null : cellsOf(presses);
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
  RivalResult simulateRival(LightsOutPuzzle puzzle, String seed, int index) {
    final (name, pace) = _roster[index];
    final random = Xoshiro128.fromSeed(seed);
    final thinkMs = switch (puzzle.difficulty) {
      Difficulty.easy => 1500,
      Difficulty.medium => 2200,
      Difficulty.hard => 3000,
    };
    const travelMs = 120; // Per row or column moved.
    const tapMs = 250;

    final remaining = solve(puzzle)!;
    var at = lightsOutCells ~/ 2;
    var moves = 0;
    // Studying the board before the first move.
    var time = thinkMs * 2;

    int travel(int to) {
      final distance =
          (to ~/ lightsOutSize - at ~/ lightsOutSize).abs() +
          (to % lightsOutSize - at % lightsOutSize).abs();
      at = to;
      return distance * travelMs;
    }

    while (remaining.isNotEmpty) {
      final cell = remaining.removeAt(random.nextInt(remaining.length));
      // Slower rivals slip more often: a wrong press, then pressing it again.
      if (random.nextInt(1000) < pace ~/ 2) {
        final wrong = random.nextInt(lightsOutCells);
        time += thinkMs + travel(wrong) + tapMs * 2;
        moves += 2;
      }
      time += thinkMs + travel(cell) + tapMs;
      moves++;
    }
    // Roughly bell-shaped noise between 80% and 120%.
    final noise = 80 + random.nextInt(21) + random.nextInt(21);
    return RivalResult(
      name: name,
      moves: moves,
      timeMs: time * pace ~/ 100 * noise ~/ 100,
    );
  }
}
