/// Searching mine layouts, written independently of lib/ as a check on the
/// solver.
library;

/// The number of mine layouts, counting up to [limit], with [total] mines that
/// show exactly the numbers of [shown] (cell to number) on a board [width] wide
/// with [cells] cells. [fixed] forces cells to hold a mine (true) or not.
/// A null [total] allows any number of mines.
int bruteMines(
  Map<int, int> shown,
  int width,
  int cells,
  int? total, {
  Map<int, bool> fixed = const {},
  int limit = 2,
}) {
  bool near(int a, int b) =>
      a != b &&
      (a ~/ width - b ~/ width).abs() <= 1 &&
      (a % width - b % width).abs() <= 1;
  final clues = [
    for (final at in shown.keys)
      [
        for (var i = 0; i < cells; i++)
          if (near(at, i) && !shown.containsKey(i)) i,
      ],
  ];
  final numbers = shown.values.toList();
  // Cells next to a number, or fixed, are tried one by one. The rest only
  // matter by how many mines they take.
  final tried = {for (final clue in clues) ...clue, ...fixed.keys}.toList()
    ..sort();
  final others = cells - shown.length - tried.length;
  final mines = <int, bool>{};
  var count = 0;

  bool fits() {
    for (var k = 0; k < clues.length; k++) {
      var placed = 0;
      var unset = 0;
      for (final cell in clues[k]) {
        if (mines[cell] == null) unset++;
        if (mines[cell] == true) placed++;
      }
      if (placed > numbers[k] || placed + unset < numbers[k]) return false;
    }
    return true;
  }

  int choose(int n, int k) {
    final small = k < n - k ? k : n - k;
    var ways = 1;
    for (var i = 0; i < small; i++) {
      ways = ways * (n - i) ~/ (i + 1);
    }
    return ways < limit ? ways : limit;
  }

  void search(int i, int placed) {
    if (count >= limit || (total != null && placed > total)) return;
    if (i == tried.length) {
      if (total == null) {
        count++;
      } else if (total - placed <= others) {
        count += choose(others, total - placed);
      }
      return;
    }
    for (final mine in [false, true]) {
      if (fixed[tried[i]] == !mine) continue;
      mines[tried[i]] = mine;
      if (fits()) search(i + 1, placed + (mine ? 1 : 0));
      mines.remove(tried[i]);
    }
  }

  if (fits()) search(0, 0);
  return count < limit ? count : limit;
}
