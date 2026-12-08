/// Light chasing, written independently of lib/ as a check on the solver.
library;

/// Fewest presses that clear [board] (bit `row * 5 + column`), or null.
int? chaseOptimum(int board) {
  int? best;
  for (var firstRow = 0; firstRow < 32; firstRow++) {
    final lit = List.generate(
      5,
      (r) => List.generate(5, (c) => (board >> (r * 5 + c)) & 1 == 1),
    );
    var presses = 0;
    void press(int r, int c) {
      presses++;
      for (final (dr, dc) in const [(0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final y = r + dr, x = c + dc;
        if (y >= 0 && y < 5 && x >= 0 && x < 5) lit[y][x] = !lit[y][x];
      }
    }

    for (var c = 0; c < 5; c++) {
      if ((firstRow >> c) & 1 == 1) press(0, c);
    }
    for (var r = 1; r < 5; r++) {
      for (var c = 0; c < 5; c++) {
        if (lit[r - 1][c]) press(r, c);
      }
    }
    if (!lit[4].contains(true) && (best == null || presses < best)) {
      best = presses;
    }
  }
  return best;
}
