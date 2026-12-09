/// Why Crowns' next hint is right, worked out from the board.
///
/// The cell and the technique come from [crownsHint], which is a frozen part of
/// the solver (see CLAUDE.md). This file finds the simplest reasoning that
/// proves the crown: the only cell left in a row, column or region, or else
/// the harder technique the solver needed.
library;

import 'dart:math';

import 'crowns.dart';
import 'hint.dart';

bool _rules(List<int> regions, int size, int a, int b) =>
    a ~/ size == b ~/ size ||
    a % size == b % size ||
    regions[a] == regions[b] ||
    ((a ~/ size - b ~/ size).abs() <= 1 && (a % size - b % size).abs() <= 1);

/// The explanation of [crownsHint] on [board] (1 for a crown), or null.
HintExplanation? explainCrowns(List<int> regions, List<int> board) {
  final hint = crownsHint(regions, board);
  if (hint == null) return null;
  final size = sqrt(regions.length).round();
  final cell = hint.cell;
  final crowns = [
    for (var i = 0; i < board.length; i++)
      if (board[i] == 1) i,
  ];
  HintExplanation make(
    String technique, {
    List<int> focus = const [],
    List<int> evidence = const [],
    Map<String, Object> args = const {},
  }) => HintExplanation(
    technique: 'crowns.$technique',
    kind: HintKind.place,
    cell: cell,
    value: 1,
    focus: focus,
    evidence: evidence,
    args: {'size': size, ...args},
  );

  final units = [
    (
      'row',
      cell ~/ size,
      [for (var c = 0; c < size; c++) cell ~/ size * size + c],
    ),
    (
      'column',
      cell % size,
      [for (var r = 0; r < size; r++) r * size + cell % size],
    ),
    (
      'region',
      regions[cell],
      [
        for (var i = 0; i < regions.length; i++)
          if (regions[i] == regions[cell]) i,
      ],
    ),
  ];
  // Only cell left: every other cell of a unit without a crown is ruled out
  // by a crown.
  for (final (name, index, unit) in units.reversed) {
    if (unit.any(crowns.contains)) continue;
    final evidence = <int>{};
    var only = true;
    for (final other in unit) {
      if (other == cell) continue;
      final by = crowns.where((c) => _rules(regions, size, c, other));
      if (by.isEmpty) {
        only = false;
        break;
      }
      evidence.add(by.first);
    }
    if (only) {
      return make(
        'single',
        focus: unit,
        evidence: evidence.toList()..sort(),
        args: {'unit': name, 'index': index},
      );
    }
  }

  final technique = CrownsTechnique.values.firstWhere(
    (t) => t.label == hint.technique,
    orElse: () => CrownsTechnique.single,
  );
  return make('advanced', evidence: crowns, args: {'method': technique.name});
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
