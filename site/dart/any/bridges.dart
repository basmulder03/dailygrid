/// Typed-in Bridges. A board is the bridges on every line of `edges`.
library;

import 'package:dailygrid/core/bridges.dart';

import 'puzzle.dart';
import 'search.dart';

class AnyBridges extends AnyPuzzle {
  factory AnyBridges(Map<Object?, Object?> input) {
    final size = input['size'];
    final islands = input['islands'];
    if (size is! int || size < 2 || size > 10 || islands is! List) {
      throw const FormatException('not a Bridges size');
    }
    final cells = ints(islands, islands.length, 0, size * size - 1);
    // In reading order, which also rules out two on one cell.
    for (var i = 1; i < cells.length; i++) {
      if (cells[i] <= cells[i - 1]) {
        throw const FormatException('islands out of order');
      }
    }
    if (cells.isEmpty) throw const FormatException('no islands');
    final numbers = ints(input['numbers'], cells.length, 1, 8);
    return AnyBridges._(BridgesMap(size, cells, numbers));
  }

  AnyBridges._(this.map);

  final BridgesMap map;

  /// The lines of bridges that cross another, overfill an island or are part
  /// of a full group cut off from the rest.
  @override
  List<int> conflicts(Object? board) {
    if (board == null) return [];
    final bridges = ints(board, map.edges.length, 0, 2);
    bool wrong(int e) {
      if (bridges[e] == 0) return false;
      final (a, b) = map.edges[e];
      if (map.blocked(bridges, e) ||
          map.need(bridges, a) < 0 ||
          map.need(bridges, b) < 0) {
        return true;
      }
      final group = map.reach(a, (f) => bridges[f] > 0);
      return group.length < map.islands &&
          group.every((i) => map.need(bridges, i) == 0);
    }

    return [
      for (var e = 0; e < bridges.length; e++)
        if (wrong(e)) e,
    ];
  }

  /// Also says which lines the board has, for the solution and the player's.
  @override
  Map<String, Object?> solve(Budget budget) {
    final lines = {
      'edges': [
        for (final (a, b) in map.edges) [a, b],
      ],
      'crossing': map.crossing,
    };
    final sums = <Sum>[
      for (var i = 0; i < map.islands; i++)
        (cells: map.edgesOf[i], least: map.numbers[i], most: map.numbers[i]),
    ];
    // Nothing crosses a bridge, and every island can still be reached. On a
    // full board that is the rest of the rules.
    bool narrow(List<int> d) {
      var changed = true;
      while (changed) {
        if (!narrowSums(sums, d)) return false;
        changed = false;
        for (var e = 0; e < d.length; e++) {
          // Bit 0 is off: the line has a bridge for certain.
          if (d[e] & 1 != 0) continue;
          for (final f in map.crossing[e]) {
            if (d[f] == 1) continue;
            if (d[f] & 1 == 0) return false;
            d[f] = 1;
            changed = true;
          }
        }
      }
      return map.reach(0, (e) => d[e] != 1).length == map.islands;
    }

    try {
      return {
        ...solved(search(List.filled(map.edges.length, 7), narrow, budget)),
        ...lines,
      };
    } on GaveUp {
      return {...answer('gaveUp'), ...lines};
    }
  }
}
