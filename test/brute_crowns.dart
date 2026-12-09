/// Placing crowns by plain column bitmasks, written independently of lib/ as a
/// check on the generator.
library;

/// The number of solutions of the board whose cell regions are [regions]
/// (`size * size` numbers, 0 to size - 1), counting up to two, and the first
/// one found as a list of 0 and 1.
(int, List<int>?) bruteCrowns(List<int> regions, int size) {
  final columns = <int>[];
  var count = 0;
  List<int>? first;

  void search() {
    final row = columns.length;
    if (row == size) {
      count++;
      first ??= [
        for (var cell = 0; cell < size * size; cell++)
          columns[cell ~/ size] == cell % size ? 1 : 0,
      ];
      return;
    }
    for (var c = 0; c < size && count < 2; c++) {
      if (columns.contains(c)) continue;
      if (row > 0 && (columns[row - 1] - c).abs() <= 1) continue;
      final region = regions[row * size + c];
      var clash = false;
      for (var r = 0; r < row; r++) {
        if (regions[r * size + columns[r]] == region) clash = true;
      }
      if (clash) continue;
      columns.add(c);
      search();
      columns.removeLast();
    }
  }

  search();
  return (count, first);
}
