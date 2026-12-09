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
/// region), or else the first confinement of the chain that leads to one, with
/// [HintExplanation.cell] where that chain ends. The open cells are worked out
/// here from the board; the frozen solver only answers when they give out.
HintExplanation? explainCrowns(List<int> regions, List<int> board) {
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
  List<int> openOf(int u) => [
    for (final c in units[u])
      if (open[c]) c,
  ];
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

  _Cut? first;
  for (var guard = 0; guard < 200; guard++) {
    // Only cell left in a unit without a crown.
    for (var u = 0; u < units.length; u++) {
      final cells = openOf(u);
      if (done[u] || cells.length != 1) continue;
      final cell = cells.first;
      if (first != null) {
        return make(
          first.technique,
          cell,
          focus: first.focus,
          evidence: first.pattern,
          eliminated: first.cut,
          args: first.args,
        );
      }
      final evidence = <int>{};
      for (final other in units[u]) {
        if (other != cell) {
          evidence.add(
            crowns.firstWhere((c) => _rules(regions, size, c, other)),
          );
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
    // Confinement: the open cells of a unit leave no room for a crown outside
    // it where they all rule the cell out.
    _Cut? step;
    for (var u = 0; u < units.length && step == null; u++) {
      final cells = openOf(u);
      if (done[u] || cells.isEmpty) continue;
      final cut = [
        for (var x = 0; x < open.length; x++)
          if (open[x] &&
              !units[u].contains(x) &&
              cells.every((c) => _rules(regions, size, x, c)))
            x,
      ];
      if (cut.isNotEmpty) {
        step = _Cut('confinement', units[u], cells, {
          'unit': _unitNames[u ~/ size],
          'index': u % size,
        }, cut);
      }
    }
    // Groups: k units of one kind whose open cells lie in just k units of
    // another kind, which keep their crowns there.
    for (var k = 2; k <= 3 && step == null; k++) {
      for (var a = 0; a < 3 && step == null; a++) {
        for (var b = 0; b < 3 && step == null; b++) {
          if (a == b) continue;
          for (final combo in _combinations(size, k)) {
            final chosen = [for (final i in combo) a * size + i];
            if (chosen.any((u) => done[u])) continue;
            final cells = {for (final u in chosen) ...openOf(u)};
            final touched = {for (final c in cells) indexOf(b, c)};
            if (touched.length != k) continue;
            final cut = [
              for (final i in touched)
                for (final c in openOf(b * size + i))
                  if (!cells.contains(c)) c,
            ];
            if (cut.isEmpty) continue;
            step = _Cut(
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
            break;
          }
        }
      }
    }
    if (step == null) break;
    first ??= step;
    for (final c in step.cut) {
      open[c] = false;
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
