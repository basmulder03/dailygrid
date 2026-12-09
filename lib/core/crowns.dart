/// Crowns (one-star Star Battle), generator version 1.
///
/// A board is `size * size` cells in rows, with `size` coloured regions. Put
/// one crown in every row, column and region; crowns never touch, not even
/// diagonally. The player's board holds 0 (empty) or 1 (a crown). Once
/// published, everything in this file must keep its output: see CLAUDE.md.
library;

import 'dart:math';

import 'grid.dart';
import 'prng.dart';
import 'puzzle.dart';

/// Solving techniques, easiest first. [level] 1 is easy, 3 is hard.
enum CrownsTechnique {
  single('Only cell left', 1, 2500),
  confinement('Confinement', 2, 7000),
  group('Pairs and triples', 3, 16000);

  const CrownsTechnique(this.label, this.level, this.rivalMs);

  final String label;
  final int level;

  /// How long an average rival takes to apply it once.
  final int rivalMs;
}

/// One crown the logic solver places, and the hardest technique it needed
/// since the crown before it.
class CrownsStep {
  const CrownsStep(this.technique, this.cell);

  final CrownsTechnique technique;
  final int cell;
}

/// What the logic solver made of a board.
class CrownsAnalysis {
  const CrownsAnalysis(this.steps, this.values, this.level);

  final List<CrownsStep> steps;

  /// The board as far as logic got: 1 for each crown.
  final List<int> values;

  /// The hardest level used.
  final int level;

  bool get solved =>
      steps.isNotEmpty && values.where((v) => v == 1).length == size;

  int get size => sqrt(values.length).round();
}

/// Cells along each side.
int crownsSize(Difficulty difficulty) => 6 + difficulty.index;

class _Solver {
  _Solver(this.regions)
    : size = sqrt(regions.length).round(),
      cand = List.filled(regions.length, true),
      crowns = [] {
    units = [
      for (var r = 0; r < size; r++)
        [for (var c = 0; c < size; c++) r * size + c],
      for (var c = 0; c < size; c++)
        [for (var r = 0; r < size; r++) r * size + c],
      for (var g = 0; g < size; g++)
        [
          for (var i = 0; i < regions.length; i++)
            if (regions[i] == g) i,
        ],
    ];
    done = List.filled(3 * size, false);
  }

  final List<int> regions;
  final int size;
  final List<bool> cand;
  final List<int> crowns;
  late final List<List<int>> units;
  late final List<bool> done;

  bool _conflict(int a, int b) =>
      a ~/ size == b ~/ size ||
      a % size == b % size ||
      regions[a] == regions[b] ||
      ((a ~/ size - b ~/ size).abs() <= 1 && (a % size - b % size).abs() <= 1);

  void place(int cell) {
    crowns.add(cell);
    for (var i = 0; i < cand.length; i++) {
      if (_conflict(cell, i)) cand[i] = false;
    }
    done[cell ~/ size] = true;
    done[size + cell % size] = true;
    done[2 * size + regions[cell]] = true;
  }

  List<int> _open(int unit) => [
    for (final cell in units[unit])
      if (cand[cell]) cell,
  ];

  /// Applies the easiest technique up to [maxLevel] that changes anything.
  /// Returns what it was, or null if none does.
  CrownsTechnique? step(int maxLevel) {
    for (final technique in CrownsTechnique.values) {
      if (technique.level > maxLevel) break;
      final found = switch (technique) {
        CrownsTechnique.single => _single(),
        CrownsTechnique.confinement => _confinement(),
        CrownsTechnique.group => _group(),
      };
      if (found) return technique;
    }
    return null;
  }

  bool _single() {
    for (var u = 0; u < units.length; u++) {
      if (done[u]) continue;
      final open = _open(u);
      if (open.length == 1) {
        place(open.first);
        return true;
      }
    }
    return false;
  }

  /// Cells outside a unit that every open cell of the unit rules out.
  bool _confinement() {
    for (var u = 0; u < units.length; u++) {
      if (done[u]) continue;
      final open = _open(u);
      if (open.isEmpty) continue;
      var changed = false;
      for (var x = 0; x < cand.length; x++) {
        if (cand[x] &&
            !units[u].contains(x) &&
            open.every((c) => _conflict(x, c))) {
          cand[x] = false;
          changed = true;
        }
      }
      if (changed) return true;
    }
    return false;
  }

  /// [k] units of one kind whose open cells lie in just [k] units of another
  /// kind: those units hold their crowns there, so nothing else in them is open.
  bool _group() {
    for (var k = 2; k <= 3; k++) {
      for (var a = 0; a < 3; a++) {
        for (var b = 0; b < 3; b++) {
          if (a == b) continue;
          for (final combo in _combinations(k)) {
            final chosen = [for (final i in combo) a * size + i];
            if (chosen.any((u) => done[u])) continue;
            final cells = {for (final u in chosen) ..._open(u)};
            final touched = <int>{
              for (final cell in cells) b * size + _index(b, cell),
            };
            if (touched.length != k) continue;
            var changed = false;
            for (final u in touched) {
              for (final cell in _open(u)) {
                if (!cells.contains(cell)) {
                  cand[cell] = false;
                  changed = true;
                }
              }
            }
            if (changed) return true;
          }
        }
      }
    }
    return false;
  }

  int _index(int kind, int cell) => switch (kind) {
    0 => cell ~/ size,
    1 => cell % size,
    _ => regions[cell],
  };

  Iterable<List<int>> _combinations(int k) sync* {
    final current = <int>[];
    Iterable<List<int>> from(int start) sync* {
      if (current.length == k) {
        yield List.of(current);
        return;
      }
      for (var i = start; i < size; i++) {
        current.add(i);
        yield* from(i + 1);
        current.removeLast();
      }
    }

    yield* from(0);
  }

  /// Steps until the next crown is placed; null if logic is stuck first.
  CrownsStep? nextCrown(int maxLevel) {
    var hardest = CrownsTechnique.single;
    while (true) {
      final technique = step(maxLevel);
      if (technique == null) return null;
      if (technique.level > hardest.level) hardest = technique;
      if (technique == CrownsTechnique.single) {
        return CrownsStep(hardest, crowns.last);
      }
    }
  }
}

/// Solves the board of [regions] (with [crowns] already placed) as far as
/// techniques up to [maxLevel] go, without guessing. Logic reaching a full
/// board also proves that it has only one solution.
CrownsAnalysis analyseCrowns(
  List<int> regions, {
  List<int> crowns = const [],
  int maxLevel = 3,
}) {
  final solver = _Solver(regions);
  crowns.forEach(solver.place);
  final steps = <CrownsStep>[];
  var level = 1;
  while (solver.crowns.length < solver.size) {
    final step = solver.nextCrown(maxLevel);
    if (step == null) break;
    steps.add(step);
    if (step.technique.level > level) level = step.technique.level;
  }
  final values = List.filled(regions.length, 0);
  for (final cell in solver.crowns) {
    values[cell] = 1;
  }
  return CrownsAnalysis(steps, values, level);
}

/// The next crown logic would place on [board] (regions given), or null.
GridHint? crownsHint(List<int> regions, List<int> board) {
  final solver = _Solver(regions);
  for (var i = 0; i < board.length; i++) {
    if (board[i] == 1) solver.place(i);
  }
  final step = solver.nextCrown(3);
  return step == null ? null : GridHint(step.cell, 1, step.technique.label);
}

/// Whether [board] has exactly one crown in every row, column and region, and
/// no two touch.
bool isCrownsSolution(List<int> regions, List<int> board) {
  final size = sqrt(regions.length).round();
  final cells = [
    for (var i = 0; i < board.length; i++)
      if (board[i] == 1) i,
  ];
  if (cells.length != size) return false;
  if ({for (final c in cells) c ~/ size}.length != size ||
      {for (final c in cells) c % size}.length != size ||
      {for (final c in cells) regions[c]}.length != size) {
    return false;
  }
  for (final a in cells) {
    for (final b in cells) {
      if (a < b &&
          (a ~/ size - b ~/ size).abs() <= 1 &&
          (a % size - b % size).abs() <= 1) {
        return false;
      }
    }
  }
  return true;
}

class CrownsPuzzle {
  const CrownsPuzzle({
    required this.regions,
    required this.solution,
    required this.difficulty,
    required this.steps,
    this.fromBank = false,
  });

  /// The region number, 0 to size - 1, of every cell.
  final List<int> regions;

  /// 1 where the crowns go, else 0.
  final List<int> solution;
  final Difficulty difficulty;

  /// How the logic solver places the crowns.
  final List<CrownsStep> steps;

  /// Whether the generator ran out of attempts and used its fallback.
  final bool fromBank;

  int get size => crownsSize(difficulty);

  /// The hardest technique level needed: 1, 2 or 3.
  int get rating => steps.map((s) => s.technique.level).reduce(max);
}

class CrownsV1 implements PuzzleEngine<CrownsPuzzle, GridMove> {
  const CrownsV1({this.maxAttempts = 400});

  /// Boards tried before falling back to the bank.
  final int maxAttempts;

  static const int rivalCount = 5;

  @override
  CrownsPuzzle generate(String seed, Difficulty difficulty) {
    final random = Xoshiro128.fromSeed(seed);
    final target = difficulty.index + 1;
    final size = crownsSize(difficulty);
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      final regions = _regions(random, size, _crownCells(random, size));
      if (!_makeUnique(random, size, regions)) continue;
      final analysis = analyseCrowns(regions);
      if (analysis.solved && analysis.level == target) {
        return CrownsPuzzle(
          regions: regions,
          solution: analysis.values,
          difficulty: difficulty,
          steps: analysis.steps,
        );
      }
    }
    return _fromBank(random, difficulty);
  }

  /// Moves cells between neighbouring regions, never keeping a change that
  /// adds solutions, until [regions] has exactly one. False if it takes too long.
  static bool _makeUnique(Xoshiro128 random, int size, List<int> regions) {
    var count = _countSolutions(regions, size);
    for (var i = 0; i < _maxMoves; i++) {
      if (count == 1) return true;
      final cell = random.nextInt(regions.length);
      final from = regions[cell];
      final neighbours = [
        if (cell >= size) cell - size,
        if (cell + size < size * size) cell + size,
        if (cell % size > 0) cell - 1,
        if (cell % size < size - 1) cell + 1,
      ].where((n) => regions[n] != from).toList();
      if (neighbours.isEmpty) continue;
      final to = regions[neighbours[random.nextInt(neighbours.length)]];
      regions[cell] = to;
      final next = _isConnected(regions, size, from)
          ? _countSolutions(regions, size)
          : size * size * size;
      if (next <= count && next > 0) {
        count = next;
      } else {
        regions[cell] = from;
      }
    }
    return count == 1;
  }

  /// Moves tried while making a board unique.
  static const int _maxMoves = 300;

  /// Whether region [number] is one piece and not empty.
  static bool _isConnected(List<int> regions, int size, int number) {
    final start = regions.indexOf(number);
    if (start < 0) return false;
    final seen = {start};
    final todo = [start];
    while (todo.isNotEmpty) {
      final cell = todo.removeLast();
      for (final n in [
        if (cell >= size) cell - size,
        if (cell + size < size * size) cell + size,
        if (cell % size > 0) cell - 1,
        if (cell % size < size - 1) cell + 1,
      ]) {
        if (regions[n] == number && seen.add(n)) todo.add(n);
      }
    }
    return seen.length == regions.where((r) => r == number).length;
  }

  /// The solutions of [regions], counted up to 40.
  static int _countSolutions(List<int> regions, int size) {
    var count = 0;
    void search(int row, int columns, int used, int previous) {
      if (count >= 40) return;
      if (row == size) {
        count++;
        return;
      }
      for (var c = 0; c < size; c++) {
        final region = 1 << regions[row * size + c];
        if (columns & (1 << c) != 0 ||
            used & region != 0 ||
            (previous - c).abs() <= 1) {
          continue;
        }
        search(row + 1, columns | (1 << c), used | region, c);
      }
    }

    search(0, 0, 0, -9);
    return count;
  }

  /// One crown per row and column, none touching: the cell of each row.
  static List<int> _crownCells(Xoshiro128 random, int size) {
    final columns = <int>[];
    bool fill(int row) {
      if (row == size) return true;
      final order = List<int>.generate(size, (i) => i);
      for (var i = size - 1; i > 0; i--) {
        final j = random.nextInt(i + 1);
        final held = order[i];
        order[i] = order[j];
        order[j] = held;
      }
      for (final c in order) {
        if (columns.contains(c) ||
            (columns.isNotEmpty && (columns.last - c).abs() <= 1)) {
          continue;
        }
        columns.add(c);
        if (fill(row + 1)) return true;
        columns.removeLast();
      }
      return false;
    }

    fill(0);
    return [for (var r = 0; r < size; r++) r * size + columns[r]];
  }

  /// Grows one region from each crown cell until the board is full.
  static List<int> _regions(Xoshiro128 random, int size, List<int> crowns) {
    final regions = List<int>.filled(size * size, -1);
    // Numbered at random so the number says nothing about the row.
    final numbers = List<int>.generate(size, (i) => i);
    for (var i = size - 1; i > 0; i--) {
      final j = random.nextInt(i + 1);
      final held = numbers[i];
      numbers[i] = numbers[j];
      numbers[j] = held;
    }
    for (var r = 0; r < size; r++) {
      regions[crowns[r]] = numbers[r];
    }
    List<int> neighbours(int cell) => [
      if (cell >= size) cell - size,
      if (cell + size < size * size) cell + size,
      if (cell % size > 0) cell - 1,
      if (cell % size < size - 1) cell + 1,
    ];
    for (var left = size * size - size; left > 0; left--) {
      final open = [
        for (var i = 0; i < regions.length; i++)
          if (regions[i] < 0 && neighbours(i).any((n) => regions[n] >= 0)) i,
      ];
      final cell = open[random.nextInt(open.length)];
      final owners = [
        for (final n in neighbours(cell))
          if (regions[n] >= 0) regions[n],
      ];
      regions[cell] = owners[random.nextInt(owners.length)];
    }
    return regions;
  }

  /// Puzzles of each difficulty, from this generator: the region of every cell.
  static const List<List<String>> bank = [
    // Easy, 6x6.
    [
      '440113400113440213433333455533333333',
      '333332333355331355305555300455444455',
      '555000535500511504111114121111122211',
      '000554000555012555111155111155133335',
    ],
    // Medium, 7x7.
    [
      '5555222555526655554660444436011144611444461114444',
      '4444444440444440031114033311333662233665253665555',
      '2233311233331123303312611111264511466455144444444',
      '2222222224433051441101141110114101011110001111160',
    ],
    // Hard, 8x8.
    [
      '7777766276666600777776001116666011116440113114001111140455144444',
      '6077333360073443007774430075772300751121000511115555555155111111',
      '4456622245562222555622205666600056677110576771100777703000000000',
      '3333077733232557332222552222655526266651666611116166111111111444',
    ],
  ];

  /// A bank puzzle turned and mirrored at random. Neither changes the number of
  /// solutions or the techniques it takes.
  static CrownsPuzzle _fromBank(Xoshiro128 random, Difficulty difficulty) {
    final entries = bank[difficulty.index];
    final text = entries[random.nextInt(entries.length)];
    final size = crownsSize(difficulty);
    final transpose = random.nextInt(2) == 1;
    final flipRows = random.nextInt(2) == 1;
    final flipColumns = random.nextInt(2) == 1;
    final regions = [
      for (var cell = 0; cell < size * size; cell++)
        () {
          var r = transpose ? cell % size : cell ~/ size;
          var c = transpose ? cell ~/ size : cell % size;
          if (flipRows) r = size - 1 - r;
          if (flipColumns) c = size - 1 - c;
          return int.parse(text[r * size + c]);
        }(),
    ];
    final analysis = analyseCrowns(regions);
    return CrownsPuzzle(
      regions: regions,
      solution: analysis.values,
      difficulty: difficulty,
      steps: analysis.steps,
      fromBank: true,
    );
  }

  @override
  bool validate(CrownsPuzzle puzzle, List<GridMove> moves) {
    final board = List<int>.filled(puzzle.regions.length, 0);
    for (final move in moves) {
      if (move.action != GridAction.enter ||
          move.cell < 0 ||
          move.cell >= board.length ||
          move.value < 0 ||
          move.value > 1) {
        return false;
      }
      board[move.cell] = move.value;
    }
    return isCrownsSolution(puzzle.regions, board);
  }

  /// The crowns in the order logic places them.
  @override
  List<GridMove>? solve(CrownsPuzzle puzzle) {
    final analysis = analyseCrowns(puzzle.regions);
    if (!analysis.solved) return null;
    return [for (final step in analysis.steps) GridMove.enter(step.cell, 1)];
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
  RivalResult simulateRival(CrownsPuzzle puzzle, String seed, int index) {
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
