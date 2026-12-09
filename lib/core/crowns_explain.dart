/// Why Crowns' next hint is right, worked out from the board.
///
/// The open cells are worked out here from the board; the frozen solver of
/// crowns.dart (see CLAUDE.md) is only asked when this gives out. The simplest
/// reasoning wins: the only cell left in a row, column or region, then
/// confinement and groups as elimination steps until a crown can be placed.
library;

import 'dart:math';

import 'crowns.dart';
import 'hint.dart';

bool _rules(List<int> regions, int size, int a, int b) =>
    a ~/ size == b ~/ size ||
    a % size == b % size ||
    regions[a] == regions[b] ||
    ((a ~/ size - b ~/ size).abs() <= 1 && (a % size - b % size).abs() <= 1);

/// An elimination step: [cut] are the open cells it rules out.
class _Cut {
  const _Cut(this.technique, this.focus, this.pattern, this.args, this.cut);

  final String technique;
  final List<int> focus;
  final List<int> pattern;
  final Map<String, Object> args;
  final List<int> cut;
}

const _unitNames = ['row', 'column', 'region'];

/// The explanation of the next hint on [board] (1 for a crown), or null. It is
/// the simplest placement there is (the only cell left in a row, column or
/// region), or else the confinement or group that the placement at the end of
/// the chain of steps needs (without its cuts the chain no longer ends in that
/// cell), with [HintExplanation.cell] where that chain ends. The open cells are worked out
/// here from the board; the frozen solver only answers when they give out.
HintExplanation? explainCrowns(List<int> regions, List<int> board) =>
    _explain(regions, board, null);

/// Whether the chain of steps still ends in the crown of [hint] when the cells
/// that its step rules out are kept (for the tests of an elimination hint: it
/// should not).
bool crownsReachesWithout(
  List<int> regions,
  List<int> board,
  HintExplanation hint,
) => _explain(regions, board, hint.eliminated.toSet())?.cell == hint.cell;

HintExplanation? _explain(List<int> regions, List<int> board, Set<int>? probe) {
  final size = sqrt(regions.length).round();
  final crowns = [
    for (var i = 0; i < board.length; i++)
      if (board[i] == 1) i,
  ];
  final units = <List<int>>[
    for (var r = 0; r < size; r++)
      [for (var c = 0; c < size; c++) r * size + c],
    for (var c = 0; c < size; c++)
      [for (var r = 0; r < size; r++) r * size + c],
    for (var g = 0; g < size; g++)
      [
        for (var i = 0; i < regions.length; i++)
          if (regions[i] == g) i,
      ],
  ];
  int indexOf(int kind, int cell) => switch (kind) {
    0 => cell ~/ size,
    1 => cell % size,
    _ => regions[cell],
  };
  final open = [
    for (var i = 0; i < board.length; i++)
      board[i] == 0 && !crowns.any((c) => _rules(regions, size, c, i)),
  ];
  final done = [for (final unit in units) unit.any(crowns.contains)];
  HintExplanation make(
    String technique,
    int cell, {
    List<int> focus = const [],
    List<int> evidence = const [],
    List<int> eliminated = const [],
    Map<String, Object> args = const {},
  }) => HintExplanation(
    technique: 'crowns.$technique',
    kind: HintKind.place,
    cell: cell,
    value: 1,
    focus: focus,
    evidence: evidence,
    eliminated: eliminated,
    args: {'size': size, ...args},
  );

  // The elimination steps on the open cells [open], simplest first, that cut
  // only cells outside [banned].
  Iterable<_Cut> steps(List<bool> open, Set<int> banned) sync* {
    List<int> openIn(int u) => [
      for (final c in units[u])
        if (open[c]) c,
    ];
    // Confinement: the open cells of a unit leave no room for a crown outside
    // it where they all rule the cell out.
    for (var u = 0; u < units.length; u++) {
      final cells = openIn(u);
      if (done[u] || cells.isEmpty) continue;
      final cut = [
        for (var x = 0; x < open.length; x++)
          if (open[x] &&
              !banned.contains(x) &&
              !units[u].contains(x) &&
              cells.every((c) => _rules(regions, size, x, c)))
            x,
      ];
      if (cut.isNotEmpty) {
        yield _Cut('confinement', units[u], cells, {
          'unit': _unitNames[u ~/ size],
          'index': u % size,
        }, cut);
      }
    }
    // Groups: k units of one kind whose open cells lie in just k units of
    // another kind, which keep their crowns there.
    for (var k = 2; k <= 3; k++) {
      for (var a = 0; a < 3; a++) {
        for (var b = 0; b < 3; b++) {
          if (a == b) continue;
          for (final combo in _combinations(size, k)) {
            final chosen = [for (final i in combo) a * size + i];
            if (chosen.any((u) => done[u])) continue;
            final cells = {for (final u in chosen) ...openIn(u)};
            final touched = {for (final c in cells) indexOf(b, c)};
            if (touched.length != k) continue;
            final cut = [
              for (final i in touched)
                for (final c in openIn(b * size + i))
                  if (!cells.contains(c) && !banned.contains(c)) c,
            ];
            if (cut.isEmpty) continue;
            yield _Cut(
              'group',
              [for (final u in chosen) ...units[u]],
              cells.toList()..sort(),
              {
                'unit': _unitNames[a],
                'indices': combo.join(','),
                'other': _unitNames[b],
                'otherIndices': (touched.toList()..sort()).join(','),
              },
              cut..sort(),
            );
          }
        }
      }
    }
  }

  // The first unit without a crown that has one open cell left: (unit, cell).
  (int, int)? lastCell(List<bool> open) {
    for (var u = 0; u < units.length; u++) {
      final cells = [
        for (final c in units[u])
          if (open[c]) c,
      ];
      if (!done[u] && cells.length == 1) return (u, cells.first);
    }
    return null;
  }

  // Follows the simplest steps until a cell is the last one of a unit.
  (int, int)? chain(Set<int> banned) {
    final work = List.of(open);
    for (var guard = 0; guard < 200; guard++) {
      final single = lastCell(work);
      if (single != null) return single;
      final step = steps(work, banned).firstOrNull;
      if (step == null) return null;
      for (final c in step.cut) {
        work[c] = false;
      }
    }
    return null;
  }

  if (probe != null) {
    final end = chain(probe);
    return end == null ? null : make('single', end.$2);
  }
  final direct = lastCell(open);
  if (direct != null) {
    final (u, cell) = direct;
    final evidence = <int>{};
    for (final other in units[u]) {
      if (other != cell) {
        evidence.add(crowns.firstWhere((c) => _rules(regions, size, c, other)));
      }
    }
    return make(
      'single',
      cell,
      focus: units[u],
      evidence: evidence.toList()..sort(),
      args: {'unit': _unitNames[u ~/ size], 'index': u % size},
    );
  }
  final target = chain({});
  if (target != null) {
    // The first step on the board that the placement cannot do without.
    for (final step in steps(open, {})) {
      final single = chain(step.cut.toSet());
      if (single == null || single.$2 != target.$2) {
        return make(
          step.technique,
          target.$2,
          focus: step.focus,
          evidence: step.pattern,
          eliminated: step.cut,
          args: step.args,
        );
      }
    }
  }
  // Beyond what is explained here.
  final hint = crownsHint(regions, board);
  if (hint == null) return null;
  return make('beyond', hint.cell, evidence: crowns);
}

Iterable<List<int>> _combinations(int size, int k) sync* {
  final current = <int>[];
  Iterable<List<int>> from(int start) sync* {
    if (current.length == k) {
      yield List.of(current);
      return;
    }
    for (var i = start; i < size; i++) {
      current.add(i);
      yield* from(i + 1);
      current.removeLast();
    }
  }

  yield* from(0);
}

/// The crowns that share a row, column or region with the crown in [cell], or
/// touch it.
List<int> crownsClashes(List<int> regions, List<int> board, int cell) {
  final size = sqrt(regions.length).round();
  return [
    for (var i = 0; i < board.length; i++)
      if (i != cell && board[i] == 1 && _rules(regions, size, i, cell)) i,
  ];
}
