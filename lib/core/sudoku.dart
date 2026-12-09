/// Sudoku, generator version 1.
///
/// A board is 81 cells, 0 for empty. Once published, everything in this file
/// (generator, solver order, fallback bank, rival names and costs) must keep its
/// output: see CLAUDE.md.
library;

import 'grid.dart';
import 'prng.dart';
import 'puzzle.dart';

/// Solving techniques, easiest first. [level] 1 is easy, 3 is hard.
enum SudokuTechnique {
  hiddenSingle('Hidden single', 1, 4000),
  nakedSingle('Naked single', 1, 5000),
  pointing('Pointing', 2, 12000),
  claiming('Claiming', 2, 14000),
  nakedPair('Naked pair', 2, 15000),
  hiddenPair('Hidden pair', 2, 22000),
  nakedTriple('Naked triple', 3, 30000),
  hiddenTriple('Hidden triple', 3, 40000),
  xWing('X-Wing', 3, 45000),
  xyWing('XY-Wing', 3, 45000);

  const SudokuTechnique(this.label, this.level, this.rivalMs);

  final String label;
  final int level;

  /// How long an average rival takes to apply it once.
  final int rivalMs;
}

/// One step of the logic solver: a placement if [cell] is not null, otherwise
/// candidates ruled out.
class SudokuStep {
  const SudokuStep(this.technique, [this.cell, this.value]);

  final SudokuTechnique technique;
  final int? cell;
  final int? value;
}

/// What the logic solver made of a board.
class SudokuAnalysis {
  const SudokuAnalysis(this.steps, this.values, this.level);

  final List<SudokuStep> steps;

  /// The board as far as logic got.
  final List<int> values;

  /// The hardest level used.
  final int level;

  bool get solved => !values.contains(0);
}

final List<List<int>> _rows = [
  for (var r = 0; r < 9; r++) [for (var c = 0; c < 9; c++) r * 9 + c],
];
final List<List<int>> _columns = [
  for (var c = 0; c < 9; c++) [for (var r = 0; r < 9; r++) r * 9 + c],
];
final List<List<int>> _boxes = [
  for (var b = 0; b < 9; b++)
    [for (var i = 0; i < 9; i++) (b ~/ 3 * 3 + i ~/ 3) * 9 + b % 3 * 3 + i % 3],
];
final List<List<int>> _units = [..._rows, ..._columns, ..._boxes];
final List<List<int>> _peers = [
  for (var cell = 0; cell < 81; cell++)
    {
      for (final unit in _units)
        if (unit.contains(cell)) ...unit,
    }.where((other) => other != cell).toList(),
];
final List<int> _bitCounts = [
  for (var mask = 0; mask < 512; mask++)
    [for (var i = 0; i < 9; i++) (mask >> i) & 1].reduce((a, b) => a + b),
];

int _row(int cell) => cell ~/ 9;
int _column(int cell) => cell % 9;
int _box(int cell) => cell ~/ 27 * 3 + cell % 9 ~/ 3;

/// The digit of a mask with one bit.
int _digit(int mask) => mask.bitLength;

class _Solver {
  _Solver(List<int> board)
    : values = List.filled(81, 0),
      candidates = List.filled(81, 0x1ff) {
    for (var cell = 0; cell < 81; cell++) {
      if (board[cell] != 0) place(cell, board[cell]);
    }
  }

  final List<int> values;

  /// Per empty cell, bit `digit - 1` for every digit still possible.
  final List<int> candidates;

  void place(int cell, int digit) {
    values[cell] = digit;
    candidates[cell] = 0;
    final keep = ~(1 << (digit - 1));
    for (final peer in _peers[cell]) {
      candidates[peer] &= keep;
    }
  }

  /// Rules [mask] out of [cells]; true if that changed anything.
  bool _remove(Iterable<int> cells, int mask) {
    var changed = false;
    for (final cell in cells) {
      if (candidates[cell] & mask != 0) {
        candidates[cell] &= ~mask;
        changed = true;
      }
    }
    return changed;
  }

  /// Applies the easiest technique up to [maxLevel] that gets anywhere.
  SudokuStep? step(int maxLevel) {
    for (final technique in SudokuTechnique.values) {
      if (technique.level > maxLevel) break;
      final step = switch (technique) {
        SudokuTechnique.hiddenSingle => _hiddenSingle(),
        SudokuTechnique.nakedSingle => _nakedSingle(),
        _ => _eliminates(technique) ? SudokuStep(technique) : null,
      };
      if (step != null) return step;
    }
    return null;
  }

  bool _eliminates(SudokuTechnique technique) => switch (technique) {
    SudokuTechnique.pointing => _intersection(_boxes, [_row, _column]),
    SudokuTechnique.claiming =>
      _intersection(_rows, [_box]) || _intersection(_columns, [_box]),
    SudokuTechnique.nakedPair => _nakedSet(2),
    SudokuTechnique.hiddenPair => _hiddenSet(2),
    SudokuTechnique.nakedTriple => _nakedSet(3),
    SudokuTechnique.hiddenTriple => _hiddenSet(3),
    SudokuTechnique.xWing => _xWing(_rows, _columns) || _xWing(_columns, _rows),
    SudokuTechnique.xyWing => _xyWing(),
    SudokuTechnique.hiddenSingle || SudokuTechnique.nakedSingle => false,
  };

  SudokuStep _placed(SudokuTechnique technique, int cell, int digit) {
    place(cell, digit);
    return SudokuStep(technique, cell, digit);
  }

  SudokuStep? _hiddenSingle() {
    // Boxes first: where people look first.
    for (var u = _units.length - 1; u >= 0; u--) {
      var once = 0;
      var more = 0;
      for (final cell in _units[u]) {
        more |= once & candidates[cell];
        once |= candidates[cell];
      }
      final single = once & ~more;
      if (single == 0) continue;
      final bit = single & -single;
      final cell = _units[u].firstWhere((c) => candidates[c] & bit != 0);
      return _placed(SudokuTechnique.hiddenSingle, cell, _digit(bit));
    }
    return null;
  }

  SudokuStep? _nakedSingle() {
    for (var cell = 0; cell < 81; cell++) {
      final mask = candidates[cell];
      if (_bitCounts[mask] == 1) {
        return _placed(SudokuTechnique.nakedSingle, cell, _digit(mask));
      }
    }
    return null;
  }

  /// A digit whose places in one of [units] all share another unit.
  bool _intersection(List<List<int>> units, List<int Function(int)> others) {
    for (final unit in units) {
      for (var bit = 1; bit < 512; bit <<= 1) {
        final places = [
          for (final cell in unit)
            if (candidates[cell] & bit != 0) cell,
        ];
        if (places.length < 2) continue;
        for (final other in others) {
          final shared = other(places.first);
          if (places.any((cell) => other(cell) != shared)) continue;
          final target = other == _row
              ? _rows[shared]
              : other == _column
              ? _columns[shared]
              : _boxes[shared];
          if (_remove(target.where((cell) => !unit.contains(cell)), bit)) {
            return true;
          }
        }
      }
    }
    return false;
  }

  /// [size] cells of a unit that hold only [size] digits between them.
  bool _nakedSet(int size) {
    for (final unit in _units) {
      final open = [
        for (final cell in unit)
          if (candidates[cell] != 0 && _bitCounts[candidates[cell]] <= size)
            cell,
      ];
      for (final set in _choose(open, size)) {
        final mask = set.fold(0, (m, cell) => m | candidates[cell]);
        if (_bitCounts[mask] == size &&
            _remove(unit.where((cell) => !set.contains(cell)), mask)) {
          return true;
        }
      }
    }
    return false;
  }

  /// [size] digits of a unit that fit in only [size] cells between them.
  bool _hiddenSet(int size) {
    for (final unit in _units) {
      final places = List.filled(9, 0); // Per digit, a mask of unit positions.
      for (var i = 0; i < 9; i++) {
        for (var d = 0; d < 9; d++) {
          if (candidates[unit[i]] & (1 << d) != 0) places[d] |= 1 << i;
        }
      }
      final open = [
        for (var d = 0; d < 9; d++)
          if (places[d] != 0 && _bitCounts[places[d]] <= size) d,
      ];
      for (final digits in _choose(open, size)) {
        final at = digits.fold(0, (m, d) => m | places[d]);
        if (_bitCounts[at] != size) continue;
        final keep = digits.fold(0, (m, d) => m | (1 << d));
        final cells = [
          for (var i = 0; i < 9; i++)
            if (at & (1 << i) != 0) unit[i],
        ];
        if (_remove(cells, 0x1ff & ~keep)) return true;
      }
    }
    return false;
  }

  bool _xWing(List<List<int>> lines, List<List<int>> crossing) {
    for (var bit = 1; bit < 512; bit <<= 1) {
      final places = [
        for (final line in lines)
          [
            for (var i = 0; i < 9; i++)
              if (candidates[line[i]] & bit != 0) i,
          ],
      ];
      for (var a = 0; a < 9; a++) {
        if (places[a].length != 2) continue;
        for (var b = a + 1; b < 9; b++) {
          if (places[b].length != 2 ||
              places[b][0] != places[a][0] ||
              places[b][1] != places[a][1]) {
            continue;
          }
          final targets = [
            for (final i in places[a])
              for (var j = 0; j < 9; j++)
                if (j != a && j != b) crossing[i][j],
          ];
          if (_remove(targets, bit)) return true;
        }
      }
    }
    return false;
  }

  bool _xyWing() {
    for (var pivot = 0; pivot < 81; pivot++) {
      final xy = candidates[pivot];
      if (_bitCounts[xy] != 2) continue;
      final wings = [
        for (final peer in _peers[pivot])
          if (_bitCounts[candidates[peer]] == 2 &&
              _bitCounts[candidates[peer] & xy] == 1)
            peer,
      ];
      for (final pair in _choose(wings, 2)) {
        final a = candidates[pair[0]];
        final b = candidates[pair[1]];
        final z = a & ~xy;
        if (z != b & ~xy || a & xy == b & xy) continue;
        final targets = _peers[pair[0]].where(
          (cell) => cell != pivot && _peers[pair[1]].contains(cell),
        );
        if (_remove(targets, z)) return true;
      }
    }
    return false;
  }
}

/// Every way to pick [size] of [items], in order.
Iterable<List<int>> _choose(List<int> items, int size, [int from = 0]) sync* {
  if (size == 0) {
    yield const [];
    return;
  }
  for (var i = from; i <= items.length - size; i++) {
    for (final rest in _choose(items, size - 1, i + 1)) {
      yield [items[i], ...rest];
    }
  }
}

/// Solves [board] as far as techniques up to [maxLevel] go, without guessing.
/// [board] must have a solution.
SudokuAnalysis analyseSudoku(List<int> board, {int maxLevel = 3}) {
  final solver = _Solver(board);
  final steps = <SudokuStep>[];
  var level = 1;
  var empty = solver.values.where((value) => value == 0).length;
  while (empty > 0) {
    final step = solver.step(maxLevel);
    if (step == null) break;
    steps.add(step);
    if (step.technique.level > level) level = step.technique.level;
    if (step.cell != null) empty--;
  }
  return SudokuAnalysis(steps, solver.values, level);
}

/// The next cell logic would fill on [board], or null if it is stuck.
GridHint? sudokuHint(List<int> board) {
  final solver = _Solver(board);
  SudokuTechnique? hardest;
  while (true) {
    final step = solver.step(3);
    if (step == null) return null;
    // Name the hardest thing it took: the single at the end is the easy part.
    if (hardest == null || step.technique.level > hardest.level) {
      hardest = step.technique;
    }
    if (step.cell != null) {
      return GridHint(step.cell!, step.value!, hardest.label);
    }
  }
}

class SudokuPuzzle {
  const SudokuPuzzle({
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
  final List<SudokuStep> steps;

  /// Whether the generator ran out of attempts and used its fallback.
  final bool fromBank;

  /// The hardest technique level needed: 1, 2 or 3.
  int get rating =>
      steps.map((s) => s.technique.level).reduce((a, b) => a > b ? a : b);
}

class SudokuV1 implements PuzzleEngine<SudokuPuzzle, GridMove> {
  const SudokuV1({this.maxAttempts = 80});

  /// Grids tried before falling back to the bank.
  final int maxAttempts;

  static const int rivalCount = 5;

  /// Search steps allowed while filling one grid.
  static const int _maxNodes = 20000;

  /// Easy keeps at least this many givens.
  static const int _easyGivens = 36;

  @override
  SudokuPuzzle generate(String seed, Difficulty difficulty) {
    final random = Xoshiro128.fromSeed(seed);
    final target = difficulty.index + 1;
    final minGivens = difficulty == Difficulty.easy ? _easyGivens : 0;
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      final solution = _fullGrid(random);
      if (solution == null) continue;
      final givens = List<int>.of(solution);
      var count = 81;
      for (final cell in _shuffled(random, 81)) {
        if (count == minGivens) break;
        givens[cell] = 0;
        // Logic alone solving it also proves there is only one solution.
        if (!analyseSudoku(givens, maxLevel: target).solved) {
          givens[cell] = solution[cell];
        } else {
          count--;
        }
      }
      final analysis = analyseSudoku(givens);
      if (analysis.level == target) {
        return SudokuPuzzle(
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

  static List<int>? _fullGrid(Xoshiro128 random) {
    final grid = List<int>.filled(81, 0);
    var nodes = 0;
    bool fill(int cell) {
      if (cell == 81) return true;
      if (++nodes > _maxNodes) return false;
      var used = 0;
      for (final peer in _peers[cell]) {
        if (grid[peer] != 0) used |= 1 << (grid[peer] - 1);
      }
      for (final d in _shuffled(random, 9)) {
        if (used & (1 << d) != 0) continue;
        grid[cell] = d + 1;
        if (fill(cell + 1)) return true;
      }
      grid[cell] = 0;
      return false;
    }

    return fill(0) ? grid : null;
  }

  /// Puzzles of each difficulty, from this generator.
  static const List<List<String>> bank = [
    // Easy.
    [
      '200401508070830912080900000020697854000000200560004001600008103000050000008149025',
      '006210000005000070000803602408760003900040020572900046250006031007001509081079000',
      '027000408090730200060025000086500003150000602002970005005600701070380029910200300',
      '403010600108000043006934000000001298000600701300009006200000364905460800041000579',
    ],
    // Medium.
    [
      '000600007000000920004000610003900070001000040050003102009706030078090004140002009',
      '020004069034700005000560000290070641000000207800200000060100000000050000000000014',
      '000810560000040001005700000071020800902000100006300002000050048009000600507002000',
      '400000020276004003090060000000073051040000000000601008620000804030900000700000306',
    ],
    // Hard.
    [
      '003000000042009006005870100000704090000908030200000010004300070051000000000500008',
      '500600930020001000094020500050070200000400000000009048000907605300000000070200300',
      '300020500002406000900100008001865002000000090030000005000000000800200030000010067',
      '430720005800005004000000008650000000000501090300200000000100006092000000008004050',
    ],
  ];

  /// A bank puzzle under a random symmetry of Sudoku, which keeps both the one
  /// solution and the techniques it takes.
  static SudokuPuzzle _fromBank(Xoshiro128 random, Difficulty difficulty) {
    final entries = bank[difficulty.index];
    final text = entries[random.nextInt(entries.length)];
    final digits = _shuffled(random, 9);

    // Bands in any order, and the rows within each band too.
    List<int> lines() => [
      for (final band in _shuffled(random, 3))
        for (final line in _shuffled(random, 3)) band * 3 + line,
    ];

    final rows = lines();
    final columns = lines();
    final transpose = random.nextInt(2) == 1;
    final givens = [
      for (var cell = 0; cell < 81; cell++)
        () {
          final r = transpose ? _column(cell) : _row(cell);
          final c = transpose ? _row(cell) : _column(cell);
          final value = int.parse(text[rows[r] * 9 + columns[c]]);
          return value == 0 ? 0 : digits[value - 1] + 1;
        }(),
    ];
    final analysis = analyseSudoku(givens);
    return SudokuPuzzle(
      givens: givens,
      solution: analysis.values,
      difficulty: difficulty,
      steps: analysis.steps,
      fromBank: true,
    );
  }

  @override
  bool validate(SudokuPuzzle puzzle, List<GridMove> moves) {
    final board = List<int>.of(puzzle.givens);
    for (final move in moves) {
      if (move.action != GridAction.enter ||
          move.cell < 0 ||
          move.cell >= 81 ||
          move.value < 0 ||
          move.value > 9 ||
          puzzle.givens[move.cell] != 0) {
        return false;
      }
      board[move.cell] = move.value;
    }
    return _units.every(
      (unit) =>
          {
            for (final cell in unit)
              if (board[cell] != 0) board[cell],
          }.length ==
          9,
    );
  }

  /// The empty cells in the order logic fills them.
  @override
  List<GridMove>? solve(SudokuPuzzle puzzle) {
    final analysis = analyseSudoku(puzzle.givens);
    if (!analysis.solved) return null;
    return [
      for (final step in analysis.steps)
        if (step.cell != null) GridMove.enter(step.cell!, step.value!),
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
  RivalResult simulateRival(SudokuPuzzle puzzle, String seed, int index) {
    final (name, pace) = _roster[index];
    final random = Xoshiro128.fromSeed(seed);
    const enterMs = 1500;
    var time = 10000; // Looking over the grid.
    var moves = 0;
    var mistakes = 0;
    var hints = 0;
    for (final step in puzzle.steps) {
      final technique = step.technique;
      // Slower rivals sometimes give up on a hard step and take a hint.
      if (technique.level > 1 && random.nextInt(1000) < pace ~/ 8) {
        hints++;
        time += technique.rivalMs ~/ 2;
      } else {
        time += technique.rivalMs;
      }
      if (step.cell == null) continue;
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
