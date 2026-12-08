/// Backtracking over whole rows, written independently of lib/ as a check on
/// the generator.
library;

/// The number of solutions of [board] (`size * size` cells: 0 empty, 1 and 2
/// the symbols), counting up to two, and the first one found.
(int, List<int>?) bruteTakuzu(List<int> board, int size) {
  final half = size ~/ 2;
  // Every row on its own: balanced, never three alike.
  final rows = <List<int>>[];
  for (var bits = 0; bits < (1 << size); bits++) {
    final row = [for (var c = 0; c < size; c++) 1 + ((bits >> c) & 1)];
    if (row.where((v) => v == 1).length != half) continue;
    var triple = false;
    for (var c = 2; c < size; c++) {
      if (row[c] == row[c - 1] && row[c] == row[c - 2]) triple = true;
    }
    if (!triple) rows.add(row);
  }
  final fitting = [
    for (var r = 0; r < size; r++)
      [
        for (final row in rows)
          if (Iterable<int>.generate(size).every(
            (c) => board[r * size + c] == 0 || board[r * size + c] == row[c],
          ))
            row,
      ],
  ];

  // Every way each column can start, given its own clues.
  final starts = [
    for (var c = 0; c < size; c++)
      {
        for (final line in rows)
          if (Iterable<int>.generate(size).every(
            (r) => board[r * size + c] == 0 || board[r * size + c] == line[r],
          ))
            for (var n = 1; n <= size; n++) line.sublist(0, n).join(),
      },
  ];

  final chosen = <List<int>>[];
  var count = 0;
  List<int>? first;

  bool columnsFit() {
    final seen = <String>{};
    for (var c = 0; c < size; c++) {
      final column = [for (final row in chosen) row[c]].join();
      if (!starts[c].contains(column)) return false;
      // No two finished columns alike.
      if (chosen.length == size && !seen.add(column)) return false;
    }
    return true;
  }

  void search() {
    if (chosen.length == size) {
      count++;
      first ??= [for (final row in chosen) ...row];
      return;
    }
    for (final row in fitting[chosen.length]) {
      if (chosen.contains(row)) continue; // No two rows alike.
      chosen.add(row);
      if (columnsFit()) search();
      chosen.removeLast();
      if (count > 1) return;
    }
  }

  search();
  return (count, first);
}
