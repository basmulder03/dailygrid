/// Plain backtracking, written independently of lib/ as a check on the
/// generator.
library;

/// The number of solutions of [board] (81 cells, 0 empty), counting up to two,
/// and the first one found.
(int, List<int>?) bruteSudoku(List<int> board) {
  final grid = List<int>.of(board);
  var count = 0;
  List<int>? first;

  bool allowed(int cell, int digit) {
    final row = cell ~/ 9;
    final column = cell % 9;
    for (var i = 0; i < 9; i++) {
      if (i != column && grid[row * 9 + i] == digit) return false;
      if (i != row && grid[i * 9 + column] == digit) return false;
      final other = (row ~/ 3 * 3 + i ~/ 3) * 9 + column ~/ 3 * 3 + i % 3;
      if (other != cell && grid[other] == digit) return false;
    }
    return true;
  }

  void search() {
    // The empty cell with the fewest digits left.
    var best = -1;
    var options = <int>[];
    for (var cell = 0; cell < 81; cell++) {
      if (grid[cell] != 0) continue;
      final digits = [
        for (var d = 1; d <= 9; d++)
          if (allowed(cell, d)) d,
      ];
      if (best < 0 || digits.length < options.length) {
        best = cell;
        options = digits;
        if (digits.length < 2) break;
      }
    }
    if (best < 0) {
      count++;
      first ??= List.of(grid);
      return;
    }
    for (final digit in options) {
      grid[best] = digit;
      search();
      grid[best] = 0;
      if (count > 1) return;
    }
  }

  for (var cell = 0; cell < 81; cell++) {
    if (grid[cell] != 0 && !allowed(cell, grid[cell])) return (0, null);
  }
  search();
  return (count, first);
}
