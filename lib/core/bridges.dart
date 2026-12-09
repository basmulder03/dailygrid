/// Bridges (Hashiwokakero), generator version 1.
///
/// Numbered islands on a square grid. Join them with straight horizontal or
/// vertical bridges, at most two between a pair, none crossing, so that every
/// island has as many bridges as its number and all are connected. The
/// player's board is the number of bridges (0 to 2) on every line that could
/// hold one. Once published, everything in this file must keep its output: see
/// CLAUDE.md.
library;

import 'dart:math';

import 'prng.dart';
import 'puzzle.dart';

/// Sets the bridges on line [edge] to [count].
class BridgeMove {
  const BridgeMove(this.edge, this.count);

  final int edge;
  final int count;
}

/// The islands of one board and the lines that could join them.
class BridgesMap {
  BridgesMap(this.size, this.cells, this.numbers) {
    final at = {for (var i = 0; i < cells.length; i++) cells[i]: i};
    for (var a = 0; a < cells.length; a++) {
      final row = cells[a] ~/ size;
      final column = cells[a] % size;
      // The next island to the right, then the next one below.
      for (var c = column + 1; c < size; c++) {
        final b = at[row * size + c];
        if (b == null) continue;
        edges.add((a, b));
        break;
      }
      for (var r = row + 1; r < size; r++) {
        final b = at[r * size + column];
        if (b == null) continue;
        edges.add((a, b));
        break;
      }
    }
    edgesOf = [
      for (var i = 0; i < cells.length; i++)
        [
          for (var e = 0; e < edges.length; e++)
            if (edges[e].$1 == i || edges[e].$2 == i) e,
        ],
    ];
    crossing = [
      for (var e = 0; e < edges.length; e++)
        [
          for (var f = 0; f < edges.length; f++)
            if (_cross(e, f) || _cross(f, e)) f,
        ],
    ];
  }

  /// Cells along each side.
  final int size;

  /// The cell of every island, in reading order. An island is known by its
  /// place in this list.
  final List<int> cells;

  /// The number on every island.
  final List<int> numbers;

  /// The two islands of every line, the upper or left one first.
  final List<(int, int)> edges = [];
  late final List<List<int>> edgesOf;

  /// The lines that cross each line.
  late final List<List<int>> crossing;

  int get islands => cells.length;

  int row(int island) => cells[island] ~/ size;
  int column(int island) => cells[island] % size;

  bool horizontal(int edge) => row(edges[edge].$1) == row(edges[edge].$2);

  /// The island at the other end of [edge].
  int other(int edge, int island) =>
      edges[edge].$1 == island ? edges[edge].$2 : edges[edge].$1;

  /// Whether the horizontal line [h] crosses the vertical line [v].
  bool _cross(int h, int v) {
    if (!horizontal(h) || horizontal(v)) return false;
    final (a, b) = edges[h];
    final (c, d) = edges[v];
    return column(c) > column(a) &&
        column(c) < column(b) &&
        row(a) > row(c) &&
        row(a) < row(d);
  }

  /// The bridges [island] still needs on [board]; negative if it has too many.
  int need(List<int> board, int island) {
    var left = numbers[island];
    for (final e in edgesOf[island]) {
      left -= board[e];
    }
    return left;
  }

  /// Whether a bridge on [board] crosses [edge].
  bool blocked(List<int> board, int edge) =>
      crossing[edge].any((f) => board[f] > 0);

  /// The islands that can be reached from [start] over the lines [open] allows.
  Set<int> reach(int start, bool Function(int edge) open) {
    final seen = {start};
    final todo = [start];
    while (todo.isNotEmpty) {
      final island = todo.removeLast();
      for (final e in edgesOf[island]) {
        final next = other(e, island);
        if (open(e) && seen.add(next)) todo.add(next);
      }
    }
    return seen;
  }
}

/// Whether [board] fills every island, crosses nothing and connects them all.
bool isBridgesSolution(BridgesMap map, List<int> board) {
  if (board.length != map.edges.length) return false;
  for (var e = 0; e < board.length; e++) {
    if (board[e] < 0 || board[e] > 2) return false;
    if (board[e] > 0 && map.blocked(board, e)) return false;
  }
  for (var i = 0; i < map.islands; i++) {
    if (map.need(board, i) != 0) return false;
  }
  return map.reach(0, (e) => board[e] > 0).length == map.islands;
}

/// Solving techniques, easiest first. [level] 1 is easy, 3 is hard.
enum BridgesTechnique {
  /// An island's number against the lines still open to it.
  count(1, 3000),

  /// The same, also counting what the neighbours can still take, and never
  /// closing off two 1s or two 2s on their own.
  capacity(2, 7000),

  /// The only line left between two parts of the board.
  cut(3, 12000),

  /// The same count again, with no line taking bridges that would finish a
  /// group cut off from the rest.
  group(3, 16000);

  const BridgesTechnique(this.level, this.rivalMs);

  final int level;

  /// How long an average rival takes to apply it once.
  final int rivalMs;
}

/// A step logic can take: line [edge] needs at least [atLeast] bridges.
class BridgesStep {
  const BridgesStep(
    this.technique,
    this.edge,
    this.atLeast,
    this.island, {
    this.side = const [],
  });

  final BridgesTechnique technique;
  final int edge;
  final int atLeast;

  /// The island the reasoning starts from.
  final int island;

  /// For a cut: the islands on [island]'s side of it.
  final List<int> side;
}

/// The most bridges line [edge] can end up with, as far as the rules of
/// [level] see from [board]. Never less than what it holds.
int bridgesLimit(BridgesMap map, List<int> board, int edge, int level) {
  final have = board[edge];
  final (a, b) = map.edges[edge];
  final needA = map.need(board, a);
  final needB = map.need(board, b);
  if (needA <= 0 || needB <= 0 || map.blocked(board, edge)) return have;
  var limit = 2;
  if (level >= 2) {
    limit = min(limit, have + min(needA, needB));
    if (map.islands > 2 && map.numbers[a] == map.numbers[b]) {
      if (map.numbers[a] == 1) limit = 0;
      if (map.numbers[a] == 2) limit = min(limit, 1);
    }
  }
  if (level >= 3) {
    for (var total = max(have, 1); total <= limit; total++) {
      if (_closesGroup(map, board, edge, total)) {
        limit = total - 1;
        break;
      }
    }
  }
  return max(limit, have);
}

/// Whether [total] bridges on [edge] would leave a group of islands, not all of
/// them, with every number met.
bool _closesGroup(BridgesMap map, List<int> board, int edge, int total) {
  final (a, b) = map.edges[edge];
  final added = total - board[edge];
  final group = map.reach(a, (e) => e == edge || board[e] > 0);
  return group.length < map.islands &&
      group.every((i) => map.need(board, i) == (i == a || i == b ? added : 0));
}

/// The first step of [technique] on [board], or null.
BridgesStep? bridgesStep(
  BridgesMap map,
  List<int> board,
  BridgesTechnique technique,
) {
  if (technique == BridgesTechnique.cut) {
    final possible = [
      for (var e = 0; e < board.length; e++)
        board[e] > 0 || bridgesLimit(map, board, e, 3) > 0,
    ];
    for (var e = 0; e < board.length; e++) {
      if (board[e] > 0 || !possible[e]) continue;
      final (a, b) = map.edges[e];
      final side = map.reach(a, (f) => f != e && possible[f]);
      if (!side.contains(b)) {
        return BridgesStep(technique, e, 1, a, side: side.toList()..sort());
      }
    }
    return null;
  }
  final limits = [
    for (var e = 0; e < board.length; e++)
      bridgesLimit(map, board, e, technique.level),
  ];
  for (var i = 0; i < map.islands; i++) {
    if (map.need(board, i) <= 0) continue;
    var most = 0;
    for (final e in map.edgesOf[i]) {
      most += limits[e];
    }
    for (final e in map.edgesOf[i]) {
      final atLeast = map.numbers[i] - (most - limits[e]);
      if (atLeast > board[e] && atLeast <= limits[e]) {
        return BridgesStep(technique, e, atLeast, i);
      }
    }
  }
  return null;
}

/// The easiest step there is on [board] with techniques up to [maxLevel].
BridgesStep? nextBridgesStep(
  BridgesMap map,
  List<int> board, {
  int maxLevel = 3,
}) {
  for (final technique in BridgesTechnique.values) {
    if (technique.level > maxLevel) break;
    final step = bridgesStep(map, board, technique);
    if (step != null) return step;
  }
  return null;
}

/// What the logic solver made of a board.
class BridgesAnalysis {
  const BridgesAnalysis(this.steps, this.board, this.level, this.solved);

  final List<BridgesStep> steps;

  /// The bridges as far as logic got.
  final List<int> board;

  /// The hardest level used.
  final int level;
  final bool solved;
}

/// Solves [map] as far as techniques up to [maxLevel] go, without guessing.
/// Logic reaching a solution also proves that it is the only one.
BridgesAnalysis analyseBridges(BridgesMap map, {int maxLevel = 3}) {
  final board = List.filled(map.edges.length, 0);
  final steps = <BridgesStep>[];
  var level = 1;
  while (true) {
    final step = nextBridgesStep(map, board, maxLevel: maxLevel);
    if (step == null) break;
    board[step.edge] = step.atLeast;
    steps.add(step);
    level = max(level, step.technique.level);
  }
  return BridgesAnalysis(steps, board, level, isBridgesSolution(map, board));
}

/// The solutions of [map] by backtracking, counted up to [limit].
int countBridgesSolutions(BridgesMap map, {int limit = 2}) {
  var count = 0;
  bool narrow(List<int> low, List<int> high) {
    var changed = true;
    while (changed) {
      changed = false;
      for (var i = 0; i < map.islands; i++) {
        var least = 0;
        var most = 0;
        for (final e in map.edgesOf[i]) {
          least += low[e];
          most += high[e];
        }
        final number = map.numbers[i];
        if (least > number || most < number) return false;
        for (final e in map.edgesOf[i]) {
          final from = number - (most - high[e]);
          final to = number - (least - low[e]);
          if (from > low[e]) {
            least += from - low[e];
            low[e] = from;
            changed = true;
          }
          if (to < high[e]) {
            most -= high[e] - to;
            high[e] = to;
            changed = true;
          }
          if (low[e] > high[e]) return false;
        }
      }
      for (var e = 0; e < low.length; e++) {
        if (low[e] == 0) continue;
        for (final f in map.crossing[e]) {
          if (low[f] > 0) return false;
          if (high[f] > 0) {
            high[f] = 0;
            changed = true;
          }
        }
      }
    }
    return map.reach(0, (e) => high[e] > 0).length == map.islands;
  }

  void search(List<int> low, List<int> high) {
    if (count >= limit || !narrow(low, high)) return;
    var open = 0;
    while (open < low.length && low[open] == high[open]) {
      open++;
    }
    if (open == low.length) {
      count++;
      return;
    }
    for (var v = low[open]; v <= high[open]; v++) {
      search(List.of(low)..[open] = v, List.of(high)..[open] = v);
    }
  }

  search(List.filled(map.edges.length, 0), List.filled(map.edges.length, 2));
  return count;
}

/// Cells along each side.
int bridgesSize(Difficulty difficulty) => const [7, 9, 10][difficulty.index];

class BridgesPuzzle {
  const BridgesPuzzle({
    required this.map,
    required this.solution,
    required this.difficulty,
    required this.steps,
    this.fromBank = false,
  });

  final BridgesMap map;

  /// The bridges on every line of [map].
  final List<int> solution;
  final Difficulty difficulty;

  /// How the logic solver builds them.
  final List<BridgesStep> steps;

  /// Whether the generator ran out of attempts and used its fallback.
  final bool fromBank;

  int get size => map.size;

  /// The hardest technique level needed: 1, 2 or 3.
  int get rating => steps.map((s) => s.technique.level).reduce(max);

  /// The board as text, a row after another: a digit for an island, else '.'.
  String get picture {
    final out = List.filled(size * size, '.');
    for (var i = 0; i < map.islands; i++) {
      out[map.cells[i]] = '${map.numbers[i]}';
    }
    return out.join();
  }
}

/// The map drawn by [picture] (see [BridgesPuzzle.picture]).
BridgesMap bridgesMapOf(String picture) {
  final cells = [
    for (var i = 0; i < picture.length; i++)
      if (picture[i] != '.') i,
  ];
  return BridgesMap(sqrt(picture.length).round(), cells, [
    for (final c in cells) int.parse(picture[c]),
  ]);
}

class BridgesV1 implements PuzzleEngine<BridgesPuzzle, BridgeMove> {
  const BridgesV1({this.maxAttempts = 2000});

  /// Layouts tried before falling back to the bank.
  final int maxAttempts;

  static const int rivalCount = 5;

  /// The fewest and most islands of each difficulty.
  static const _islands = [(9, 12), (15, 19), (19, 24)];

  @override
  BridgesPuzzle generate(String seed, Difficulty difficulty) {
    final random = Xoshiro128.fromSeed(seed);
    final size = bridgesSize(difficulty);
    final (fewest, most) = _islands[difficulty.index];
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      final map = _grow(
        random,
        size,
        fewest + random.nextInt(most - fewest + 1),
      );
      if (map == null) continue;
      final analysis = analyseBridges(map);
      if (analysis.solved &&
          analysis.level == difficulty.index + 1 &&
          countBridgesSolutions(map) == 1) {
        return BridgesPuzzle(
          map: map,
          solution: analysis.board,
          difficulty: difficulty,
          steps: analysis.steps,
        );
      }
    }
    return _fromBank(random, difficulty);
  }

  /// Grows a connected layout of [wanted] islands, each new one at the end of a
  /// bridge from an old one, then adds a few more bridges. Null if it gets
  /// stuck. Islands are never next to each other.
  static BridgesMap? _grow(Xoshiro128 random, int size, int wanted) {
    const empty = 0, island = 1, bridge = 2;
    final grid = List.filled(size * size, empty);
    final islands = [random.nextInt(size * size)];
    grid[islands.first] = island;
    final built = <(int, int), int>{};
    const directions = [(-1, 0), (1, 0), (0, -1), (0, 1)];
    bool isIsland(int r, int c) =>
        r >= 0 &&
        r < size &&
        c >= 0 &&
        c < size &&
        grid[r * size + c] == island;
    for (var tries = 0; tries < 400 && islands.length < wanted; tries++) {
      final from = islands[random.nextInt(islands.length)];
      final (dr, dc) = directions[random.nextInt(4)];
      var r = from ~/ size + dr;
      var c = from % size + dc;
      final path = <int>[];
      final ends = <int>[];
      while (r >= 0 && r < size && c >= 0 && c < size) {
        final cell = r * size + c;
        if (grid[cell] != empty) break;
        if (path.isNotEmpty &&
            !directions.any((d) => isIsland(r + d.$1, c + d.$2))) {
          ends.add(path.length);
        }
        path.add(cell);
        r += dr;
        c += dc;
      }
      if (ends.isEmpty) continue;
      final length = ends[random.nextInt(ends.length)];
      final to = path[length];
      grid[to] = island;
      for (final cell in path.take(length)) {
        grid[cell] = bridge;
      }
      islands.add(to);
      built[(min(from, to), max(from, to))] = random.nextInt(3) == 0 ? 2 : 1;
    }
    if (islands.length < wanted) return null;
    islands.sort();
    final shape = BridgesMap(size, islands, List.filled(islands.length, 0));
    final counts = [
      for (final (a, b) in shape.edges) built[(islands[a], islands[b])] ?? 0,
    ];
    // Loops: some of the lines that are still free.
    for (var e = 0; e < counts.length; e++) {
      if (counts[e] > 0 || random.nextInt(4) != 0) continue;
      final (a, b) = shape.edges[e];
      final step = shape.horizontal(e) ? 1 : size;
      var free = !shape.blocked(counts, e);
      for (var c = islands[a] + step; c < islands[b]; c += step) {
        if (grid[c] == island) free = false;
      }
      if (free) counts[e] = 1 + random.nextInt(2);
    }
    return BridgesMap(size, islands, [
      for (var i = 0; i < islands.length; i++) -shape.need(counts, i),
    ]);
  }

  /// Puzzles of each difficulty, from this generator, as pictures.
  static const List<List<String>> bank = [
    // Easy, 7x7.
    [
      '3..3.2..2..4.35.2.....1..2.........3.....4.......',
      '2.5...3..........3.3...........1..1..4..3.2.....1',
      '.3....32.2.3...1.....3...3..........2..4.2.......',
      '4.....4.3...4..............2.2...5........3....3.',
    ],
    // Medium, 9x9.
    [
      '2.3.6.3.1.....1.3.....3..............2..5..4.......1..3...3..1..........2.1.3.3..',
      '.3...3.1.2.3.1.....2.......3.6.1...........1............................2.5..3.2.',
      '3...2...2.......2..........5......4...3...3.2.........4.3.1.3..........11.1....2.',
      '1.4..3.1....3..3.31...........4..3..4.3.....4.........5...3.2.1.........1.....1..',
    ],
    // Hard, 10x10.
    [
      '3..2..2..4..3....3..............4.2........2...3..4.5.4....5.....2..1.............1..2.2.32...1.....',
      '3.....4.4..1................2............2..3.4.2........2........1.2..1..4..4..4.....2.....2.....3.',
      '.2.3.....21...1.3..............2..1.5..3..............1.2..1.1........2..5.....3...........1.3...1.1',
      '.2...1.2.3...........3.......4...2..4.3...3.3......2......2.....1.......3...4..4.2.....1..2.4.3....2',
    ],
  ];

  /// A bank puzzle turned and mirrored at random. Neither changes the number of
  /// solutions or the techniques it takes.
  static BridgesPuzzle _fromBank(Xoshiro128 random, Difficulty difficulty) {
    final entries = bank[difficulty.index];
    final text = entries[random.nextInt(entries.length)];
    final size = bridgesSize(difficulty);
    final transpose = random.nextInt(2) == 1;
    final flipRows = random.nextInt(2) == 1;
    final flipColumns = random.nextInt(2) == 1;
    final map = bridgesMapOf(
      [
        for (var cell = 0; cell < size * size; cell++)
          () {
            var r = transpose ? cell % size : cell ~/ size;
            var c = transpose ? cell ~/ size : cell % size;
            if (flipRows) r = size - 1 - r;
            if (flipColumns) c = size - 1 - c;
            return text[r * size + c];
          }(),
      ].join(),
    );
    final analysis = analyseBridges(map);
    return BridgesPuzzle(
      map: map,
      solution: analysis.board,
      difficulty: difficulty,
      steps: analysis.steps,
      fromBank: true,
    );
  }

  @override
  bool validate(BridgesPuzzle puzzle, List<BridgeMove> moves) {
    final board = List.filled(puzzle.map.edges.length, 0);
    for (final move in moves) {
      if (move.edge < 0 ||
          move.edge >= board.length ||
          move.count < 0 ||
          move.count > 2 ||
          (move.count > 0 && puzzle.map.blocked(board, move.edge))) {
        return false;
      }
      board[move.edge] = move.count;
    }
    return isBridgesSolution(puzzle.map, board);
  }

  /// The bridges in the order logic builds them.
  @override
  List<BridgeMove>? solve(BridgesPuzzle puzzle) {
    final analysis = analyseBridges(puzzle.map);
    if (!analysis.solved) return null;
    return [
      for (final step in analysis.steps) BridgeMove(step.edge, step.atLeast),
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
  RivalResult simulateRival(BridgesPuzzle puzzle, String seed, int index) {
    final (name, pace) = _roster[index];
    final random = Xoshiro128.fromSeed(seed);
    const enterMs = 900;
    var time = 6000; // Looking over the islands.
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
