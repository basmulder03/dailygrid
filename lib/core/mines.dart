/// Minesweeper without guessing, generator version 1. Not released yet.
///
/// The player starts with one cell opened, knows how many mines there are, and
/// can always find the next safe cell by logic (see `mines_solver.dart`).
library;

import 'dart:math';

import 'grid.dart';
import 'mines_solver.dart';
import 'prng.dart';
import 'puzzle.dart';

class MinesPuzzle {
  const MinesPuzzle({
    required this.mines,
    required this.start,
    required this.difficulty,
    required this.steps,
    this.fromBank = false,
  });

  /// 1 where the mines are, else 0.
  final List<int> mines;

  /// The cell that is open from the beginning. It is a zero.
  final int start;
  final Difficulty difficulty;

  /// How the logic solver gets from the opening to every safe cell.
  final List<MinesDeduction> steps;

  /// Whether the generator ran out of attempts and used its fallback.
  final bool fromBank;

  int get width => minesShape(difficulty).$1;
  int get height => minesShape(difficulty).$2;
  int get mineCount => minesShape(difficulty).$3;

  /// The hardest technique level needed: 1, 2 or 3.
  int get rating => steps.map((s) => s.technique.level).fold(1, max);

  /// The board as the player first sees it.
  List<int> opening() {
    final view = List.filled(mines.length, minesHidden);
    openMines(view, mines, width, start);
    return view;
  }
}

/// Solves from the opening as far as logic goes. Null unless that opens every
/// safe cell.
List<MinesDeduction>? _analyse(List<int> mines, int start, Difficulty d) {
  final (width, _, count) = minesShape(d);
  final view = List.filled(mines.length, minesHidden);
  openMines(view, mines, width, start);
  final steps = <MinesDeduction>[];
  var closed = view.where((v) => v < 0).length;
  while (closed > count) {
    final step = nextMinesDeduction(view, width, count, maxLevel: d.index + 1);
    if (step == null) return null;
    steps.add(step);
    if (step.mine) {
      view[step.cell] = minesMine;
    } else {
      openMines(view, mines, width, step.cell);
      closed = view.where((v) => v < 0).length;
    }
  }
  return steps;
}

class MinesV1 implements PuzzleEngine<MinesPuzzle, GridMove> {
  const MinesV1({this.maxAttempts = 400});

  /// Boards tried before falling back to the bank.
  final int maxAttempts;

  static const int rivalCount = 5;

  @override
  MinesPuzzle generate(String seed, Difficulty difficulty) {
    final random = Xoshiro128.fromSeed(seed);
    final (width, height, count) = minesShape(difficulty);
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      final start = random.nextInt(width * height);
      final clear = {start, ...neighbours(start, width, width * height)};
      final free = [
        for (var i = 0; i < width * height; i++)
          if (!clear.contains(i)) i,
      ];
      final mines = List.filled(width * height, 0);
      for (var i = 0; i < count; i++) {
        mines[free.removeAt(random.nextInt(free.length))] = 1;
      }
      final steps = _analyse(mines, start, difficulty);
      // No steps: the opening already solved it.
      if (steps == null || steps.isEmpty) continue;
      final puzzle = MinesPuzzle(
        mines: mines,
        start: start,
        difficulty: difficulty,
        steps: steps,
      );
      if (puzzle.rating == difficulty.index + 1) return puzzle;
    }
    return _fromBank(random, difficulty);
  }

  /// Boards of each difficulty from this generator: the mines and the start.
  static const List<List<(String, int)>> bank = [
    // Easy.
    [
      ('0001000010001001000010000010000000000000010000000100000010100000', 45),
      ('0000000000000000111110000001000100000000000000010100000000100000', 3),
      ('0010000000000100000000110000000000100000011000000000000110000001', 18),
    ],
    // Medium.
    [
      (
        '10100001000000000001000000010100010010000001000000001010101100010000000000000000',
        4,
      ),
      (
        '00000100000000100010100001000110111000100000000001000010000000000100000000100000',
        8,
      ),
      (
        '00001000000000010000000001010001000001000001000001010000000100010001000101000001',
        77,
      ),
    ],
    // Hard.
    [
      (
        '000000000010000000000000000000010100001000010000001110000000000000110000000000010101111000001001110',
        5,
      ),
      (
        '000001010000000001000001000000110100010001001000000101100000000001000100001000000010000100000110000',
        11,
      ),
      (
        '001000100000000000100000000001000000110000000101100000100010100000010000000100000100000000100110110',
        79,
      ),
    ],
  ];

  /// A bank puzzle mirrored at random, which changes nothing about its logic.
  static MinesPuzzle _fromBank(Xoshiro128 random, Difficulty difficulty) {
    final entries = bank[difficulty.index];
    final (text, start) = entries[random.nextInt(entries.length)];
    final (width, height, _) = minesShape(difficulty);
    final flipRows = random.nextInt(2) == 1;
    final flipColumns = random.nextInt(2) == 1;
    int turn(int cell) {
      final r = cell ~/ width;
      final c = cell % width;
      return (flipRows ? height - 1 - r : r) * width +
          (flipColumns ? width - 1 - c : c);
    }

    final mines = [
      for (var i = 0; i < text.length; i++) int.parse(text[turn(i)]),
    ];
    return MinesPuzzle(
      mines: mines,
      start: turn(start),
      difficulty: difficulty,
      steps: _analyse(mines, turn(start), difficulty)!,
      fromBank: true,
    );
  }

  /// A move opens a cell (value 1). Solved when every safe cell is open and no
  /// mine was.
  @override
  bool validate(MinesPuzzle puzzle, List<GridMove> moves) {
    final view = puzzle.opening();
    for (final move in moves) {
      if (move.action != GridAction.enter ||
          move.value != 1 ||
          move.cell < 0 ||
          move.cell >= view.length ||
          puzzle.mines[move.cell] == 1) {
        return false;
      }
      openMines(view, puzzle.mines, puzzle.width, move.cell);
    }
    return view.where((v) => v < 0).length == puzzle.mineCount;
  }

  /// The cells in the order logic opens them.
  @override
  List<GridMove>? solve(MinesPuzzle puzzle) {
    final steps = _analyse(puzzle.mines, puzzle.start, puzzle.difficulty);
    if (steps == null) return null;
    return [
      for (final step in steps)
        if (!step.mine) GridMove.enter(step.cell, 1),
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
  RivalResult simulateRival(MinesPuzzle puzzle, String seed, int index) {
    final (name, pace) = _roster[index];
    final random = Xoshiro128.fromSeed(seed);
    const tapMs = 700;
    var time = 3000; // Looking over the grid.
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
      if (random.nextInt(1000) < pace ~/ 40) {
        mistakes++;
        time += technique.rivalMs + tapMs;
      }
      time += tapMs;
      if (!step.mine) moves++;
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
