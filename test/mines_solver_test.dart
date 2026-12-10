import 'package:dailygrid/core/mines_solver.dart';
import 'package:dailygrid/core/prng.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:flutter_test/flutter_test.dart';

import 'brute_mines.dart';

// Flagged-mine cells are left unknown to the oracle (deliberately weaker).
Map<int, int> shown(List<int> view) => {
  for (var i = 0; i < view.length; i++)
    if (view[i] >= 0) i: view[i],
};

/// Checks that [step] is forced: no layout fits with the other value.
void checkForced(List<int> view, int width, int count, MinesDeduction step) {
  expect(view[step.cell], minesHidden);
  final other = bruteMines(
    shown(view),
    width,
    view.length,
    count,
    fixed: {step.cell: !step.mine},
  );
  expect(other, 0, reason: 'cell ${step.cell}');
}

void main() {
  test('the brute force counts', () {
    // A 1 in the middle of three cells: the mine is left or right.
    expect(bruteMines({1: 1}, 3, 3, 1), 2);
    expect(bruteMines({1: 1}, 3, 3, 1, fixed: {0: true}), 1);
    expect(bruteMines({1: 1}, 3, 3, 2), 0);
    // Away from the number only the count matters.
    expect(bruteMines({0: 0}, 4, 4, 1, limit: 9), 2);
    // More mines than half the free cells: C(3, 3) is 1, C(6, 5) is 6.
    expect(bruteMines({}, 3, 3, 3), 1);
    expect(bruteMines({}, 3, 6, 5, limit: 9), 6);
  });

  for (final difficulty in Difficulty.values) {
    test('random ${difficulty.name} layouts: every step is forced', () {
      final (width, height, count) = minesShape(difficulty);
      final cells = width * height;
      var steps = 0;
      for (var i = 0; i < 40; i++) {
        final rng = Xoshiro128.fromSeed('solver|$i|${difficulty.name}');
        final mines = List.filled(cells, 0);
        for (var placed = 0; placed < count;) {
          final at = rng.nextInt(cells);
          if (mines[at] == 0) {
            mines[at] = 1;
            placed++;
          }
        }
        final zeros = [
          for (var c = 0; c < cells; c++)
            if (mines[c] == 0 &&
                neighbours(c, width, cells).every((n) => mines[n] == 0))
              c,
        ];
        if (zeros.isEmpty) continue;
        final view = List.filled(cells, minesHidden);
        openMines(view, mines, width, zeros[rng.nextInt(zeros.length)]);
        while (true) {
          final step = nextMinesDeduction(view, width, count);
          if (step == null) break;
          steps++;
          expect(mines[step.cell], step.mine ? 1 : 0, reason: 'seed $i');
          checkForced(view, width, count, step);
          if (step.mine) {
            view[step.cell] = minesMine;
          } else {
            openMines(view, mines, width, step.cell);
          }
        }
      }
      expect(steps, greaterThan(0));
    });
  }

  /// Solves [rows] (digits, '.' hidden, '*' known mine) one step.
  MinesDeduction first(List<String> rows, int count) {
    final width = rows.first.length;
    final view = [
      for (final c in rows.join().split(''))
        c == '.' ? minesHidden : (c == '*' ? minesMine : int.parse(c)),
    ];
    final step = nextMinesDeduction(view, width, count)!;
    checkForced(view, width, count, step);
    return step;
  }

  test('single: a number with as many hidden cells as mines', () {
    final step = first(['3.', '..'], 3);
    expect(step.technique, MinesTechnique.single);
    expect(step.technique.level, 1);
    expect(step.mine, isTrue);
  });

  test('pair: a 1 beside a 2 shows the end cell', () {
    // The first 1 sees two cells, the 2 sees those and a third: it is a mine.
    final step = first(['....', '1221'], 2);
    expect(step.technique, MinesTechnique.pair);
    expect(step.technique.level, 2);
  });

  test('triple: three numbers together', () {
    final step = first(['..10', '..21', '....'], 4);
    expect(step.technique, MinesTechnique.triple);
    expect(step.technique.level, 3);
  });

  test('total: only the count of mines left shows it', () {
    final step = first(['1..', '...'], 1);
    expect(step.technique, MinesTechnique.total);
    expect(step.technique.level, 3);
    expect(step.mine, isFalse);
  });
}
