/// Minesweeper without guessing: the logic solver. Not used by the app yet.
///
/// A board is `width * height` cells in rows. The player starts with one cell
/// opened, knows how many mines there are, and can find the next safe cell by
/// logic.
library;

import 'puzzle.dart';

/// A cell of a view that is not opened. An opened cell holds its number.
const int minesHidden = -1;

/// A hidden cell of a view that is proven to be a mine.
const int minesMine = -2;

/// Solving techniques, easiest first. [level] 1 is easy, 3 is hard.
enum MinesTechnique {
  single('One number', 1, 1500),
  pair('Two numbers', 2, 6000),
  triple('Three numbers', 3, 12000),
  total('Mines left', 3, 15000);

  const MinesTechnique(this.label, this.level, this.rivalMs);

  final String label;
  final int level;

  /// How long an average rival takes to apply it once.
  final int rivalMs;
}

/// One cell proven safe or a mine, and the numbered cells that prove it.
class MinesDeduction {
  const MinesDeduction(this.technique, this.cell, this.mine, this.clues);

  final MinesTechnique technique;
  final int cell;
  final bool mine;
  final List<int> clues;
}

/// Width, height and mines.
(int, int, int) minesShape(Difficulty difficulty) =>
    const [(8, 8, 10), (8, 10, 15), (9, 11, 20)][difficulty.index];

/// The cells next to [cell].
List<int> neighbours(int cell, int width, int cells) => [
  for (var r = cell ~/ width - 1; r <= cell ~/ width + 1; r++)
    for (var c = cell % width - 1; c <= cell % width + 1; c++)
      if (r >= 0 &&
          c >= 0 &&
          c < width &&
          r * width + c < cells &&
          r * width + c != cell)
        r * width + c,
];

/// Opens the safe [cell] of [view], and everything around it if it is a zero.
void openMines(List<int> view, List<int> mines, int width, int cell) {
  if (view[cell] != minesHidden) return;
  final around = neighbours(cell, width, view.length);
  view[cell] = around.where((n) => mines[n] == 1).length;
  if (view[cell] == 0) {
    for (final n in around) {
      openMines(view, mines, width, n);
    }
  }
}

/// [need] mines among [cells], as said by the number at [at].
typedef _Rule = ({int at, List<int> cells, int need});

/// Tries every way to place mines in the cells of [rules] that fits them all.
/// Returns a cell that is the same in every one, and whether it is a mine.
(int, bool)? _forced(List<_Rule> rules) {
  final cells = {for (final rule in rules) ...rule.cells}.toList();
  final touching = [
    for (final cell in cells)
      [
        for (var k = 0; k < rules.length; k++)
          if (rules[k].cells.contains(cell)) k,
      ],
  ];
  final need = [for (final rule in rules) rule.need];
  final open = [for (final rule in rules) rule.cells.length];
  final values = List.filled(cells.length, 0);
  // Bit 1: seen safe. Bit 2: seen as a mine.
  final seen = List.filled(cells.length, 0);
  void fill(int i) {
    if (i == cells.length) {
      for (var j = 0; j < i; j++) {
        seen[j] |= 1 << values[j];
      }
      return;
    }
    for (var v = 0; v <= 1; v++) {
      var fits = true;
      for (final k in touching[i]) {
        need[k] -= v;
        open[k]--;
        if (need[k] < 0 || need[k] > open[k]) fits = false;
      }
      values[i] = v;
      if (fits) fill(i + 1);
      for (final k in touching[i]) {
        need[k] += v;
        open[k]++;
      }
    }
  }

  fill(0);
  final i = seen.indexWhere((s) => s == 1 || s == 2);
  return i < 0 ? null : (cells[i], seen[i] == 2);
}

/// The groups of rules a technique looks at: connected numbers, or for
/// [MinesTechnique.total] all of them and the count of mines left.
Iterable<List<_Rule>> _groups(
  MinesTechnique technique,
  List<_Rule> rules,
  _Rule rest,
) sync* {
  bool touch(_Rule a, _Rule b) => a.cells.any(b.cells.contains);
  switch (technique) {
    case MinesTechnique.single:
      for (final a in rules) {
        yield [a];
      }
    case MinesTechnique.pair:
      for (final a in rules) {
        for (final b in rules) {
          if (a.at < b.at && touch(a, b)) yield [a, b];
        }
      }
    case MinesTechnique.triple:
      for (final b in rules) {
        final near = [
          for (final a in rules)
            if (a.at != b.at && touch(a, b)) a,
        ];
        for (final a in near) {
          for (final c in near) {
            if (a.at < c.at) yield [a, b, c];
          }
        }
      }
    case MinesTechnique.total:
      // Only near the end, when a person can count it through.
      if (rest.cells.length <= 20) yield [...rules, rest];
  }
}

/// The easiest deduction that follows from [view] and the number of [mines] on
/// the board, using techniques up to [maxLevel]; null if there is none. Every
/// cell of [view] marked [minesMine] must really be one.
MinesDeduction? nextMinesDeduction(
  List<int> view,
  int width,
  int mines, {
  int maxLevel = 3,
}) {
  final rules = <_Rule>[];
  for (var at = 0; at < view.length; at++) {
    if (view[at] < 0) continue;
    final around = neighbours(at, width, view.length);
    final cells = [
      for (final n in around)
        if (view[n] == minesHidden) n,
    ];
    final found = around.where((n) => view[n] == minesMine).length;
    if (cells.isNotEmpty) {
      rules.add((at: at, cells: cells, need: view[at] - found));
    }
  }
  final rest = (
    at: -1,
    cells: [
      for (var i = 0; i < view.length; i++)
        if (view[i] == minesHidden) i,
    ],
    need: mines - view.where((v) => v == minesMine).length,
  );
  for (final technique in MinesTechnique.values) {
    if (technique.level > maxLevel) break;
    for (final group in _groups(technique, rules, rest)) {
      final found = _forced(group);
      if (found != null) {
        return MinesDeduction(technique, found.$1, found.$2, [
          for (final rule in group)
            if (rule.at >= 0) rule.at,
        ]);
      }
    }
  }
  return null;
}
