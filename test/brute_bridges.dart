/// Every way of building the bridges, by plain backtracking, written
/// independently of lib/ as a check on the generator and the hints.
library;

/// A line between two islands (the earlier one first), by their numbers in
/// reading order.
typedef Line = (int, int);

/// The pairs of islands (in cells [cells] of a grid [size] across) in one row
/// or column with no island between them.
List<Line> bruteLines(int size, List<int> cells) {
  bool between(int a, int b, int c) => c > a && c < b;
  return [
    for (var i = 0; i < cells.length; i++)
      for (var j = i + 1; j < cells.length; j++)
        if (cells[i] ~/ size == cells[j] ~/ size &&
                !cells.any((c) => between(cells[i], cells[j], c)) ||
            cells[i] % size == cells[j] % size &&
                !cells.any(
                  (c) =>
                      c % size == cells[i] % size &&
                      between(cells[i], cells[j], c),
                ))
          (i, j),
  ];
}

/// Whether two lines cross: they share a cell that is an end of neither.
bool bruteCross(int size, List<int> cells, Line a, Line b) {
  Set<int> inside(Line line) {
    final from = cells[line.$1];
    final to = cells[line.$2];
    final step = from ~/ size == to ~/ size ? 1 : size;
    return {for (var c = from + step; c < to; c += step) c};
  }

  return inside(a).intersection(inside(b)).isNotEmpty;
}

/// The number of solutions with at least [least] and at most [most] bridges on
/// the lines they name, counting up to two, and the first one found.
(int, Map<Line, int>?) bruteBridges(
  int size,
  List<int> cells,
  List<int> numbers, {
  Map<Line, int> least = const {},
  Map<Line, int> most = const {},
}) {
  final lines = bruteLines(size, cells);
  final crossed = [
    for (var i = 0; i < lines.length; i++)
      [
        for (var j = 0; j < i; j++)
          if (bruteCross(size, cells, lines[i], lines[j])) j,
      ],
  ];
  final sum = List.filled(cells.length, 0);
  // What the lines not yet chosen could still add to each island.
  final room = List.filled(cells.length, 0);
  for (final (a, b) in lines) {
    room[a] += 2;
    room[b] += 2;
  }
  final chosen = <int>[];
  var count = 0;
  Map<Line, int>? first;

  bool connected() {
    final seen = {0};
    var grew = true;
    while (grew) {
      grew = false;
      for (var i = 0; i < lines.length; i++) {
        final (a, b) = lines[i];
        if (chosen[i] > 0 && seen.contains(a) != seen.contains(b)) {
          seen.addAll([a, b]);
          grew = true;
        }
      }
    }
    return seen.length == cells.length;
  }

  void search() {
    final at = chosen.length;
    if (at == lines.length) {
      for (var i = 0; i < cells.length; i++) {
        if (sum[i] != numbers[i]) return;
      }
      if (!connected()) return;
      count++;
      first ??= {for (var i = 0; i < lines.length; i++) lines[i]: chosen[i]};
      return;
    }
    final (a, b) = lines[at];
    room[a] -= 2;
    room[b] -= 2;
    final top = most[lines[at]] ?? 2;
    for (var v = least[lines[at]] ?? 0; v <= top && count < 2; v++) {
      if (v > 0 && crossed[at].any((j) => chosen[j] > 0)) break;
      sum[a] += v;
      sum[b] += v;
      if ([
        a,
        b,
      ].every((i) => sum[i] <= numbers[i] && sum[i] + room[i] >= numbers[i])) {
        chosen.add(v);
        search();
        chosen.removeLast();
      }
      sum[a] -= v;
      sum[b] -= v;
    }
    room[a] += 2;
    room[b] += 2;
  }

  search();
  return (count, first);
}
