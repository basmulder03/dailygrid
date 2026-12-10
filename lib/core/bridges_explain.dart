/// Why Bridges' next hint is right, worked out from the board.
///
/// Every step of the solver in bridges.dart follows from the bridges on the
/// board alone, so the simplest step there is can be told as it is.
///
/// In a Bridges [HintExplanation], [HintExplanation.cell], `focus` and
/// `evidence` are islands, not grid cells. `args['edge']` is the line the hint
/// is about and `args['atLeast']` the bridges it gets; `value` is that number
/// too, or for a conflict the bridges the line has.
library;

import 'bridges.dart';
import 'hint.dart';

/// Where [island] and the island at the other end of [edge] are.
Map<String, Object> _places(BridgesMap map, int island, int edge) {
  final to = map.other(edge, island);
  return {
    'edge': edge,
    'row': map.row(island),
    'column': map.column(island),
    'toRow': map.row(to),
    'toColumn': map.column(to),
  };
}

/// The explanation of the next hint on [board] (bridges per line), or null if
/// it is solved. A line with more bridges than [solution] comes first.
/// Otherwise it is the first step of the easiest technique that applies; only
/// if none does, `bridges.beyond` gives a line of the solution without a
/// reason.
HintExplanation? explainBridges(
  BridgesMap map,
  List<int> board,
  List<int> solution,
) {
  for (var e = 0; e < board.length; e++) {
    if (board[e] <= solution[e]) continue;
    final (a, b) = map.edges[e];
    return HintExplanation(
      technique: 'bridges.conflict',
      kind: HintKind.conflict,
      cell: a,
      value: board[e],
      evidence: [a, b],
      args: {
        ..._places(map, a, e),
        // Whether it shows on the board: an island with too many bridges.
        'over': map.need(board, a) < 0 || map.need(board, b) < 0,
      },
    );
  }
  final step = nextBridgesStep(map, board);
  if (step == null) {
    for (var e = 0; e < board.length; e++) {
      if (board[e] == solution[e]) continue;
      final (a, b) = map.edges[e];
      return HintExplanation(
        technique: 'bridges.beyond',
        kind: HintKind.place,
        cell: a,
        value: solution[e],
        evidence: [a, b],
        args: {..._places(map, a, e), 'atLeast': solution[e]},
      );
    }
    return null;
  }
  final island = step.island;
  final edge = step.edge;
  final cut = step.technique == BridgesTechnique.cut;
  var others = 0;
  if (!cut) {
    for (final f in map.edgesOf[island]) {
      if (f != edge) {
        others += bridgesLimit(map, board, f, step.technique.level) - board[f];
      }
    }
  }
  return HintExplanation(
    technique: 'bridges.${step.technique.name}',
    kind: HintKind.place,
    cell: island,
    value: step.atLeast,
    // A cut looks at the islands on one side; a count at the neighbours.
    focus: cut
        ? step.side
        : [for (final f in map.edgesOf[island]) map.other(f, island)],
    evidence: [island, map.other(edge, island)],
    args: {
      ..._places(map, island, edge),
      'atLeast': step.atLeast,
      'have': board[edge],
      'number': map.numbers[island],
      'need': map.need(board, island),
      // The most the island's other lines can still take.
      'others': others,
    },
  );
}
