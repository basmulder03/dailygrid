/// Why Takuzu's next hint is right, worked out from the board.
///
/// The cell, the value and the technique come from [takuzuHint], which is
/// frozen (see CLAUDE.md). This file finds the cells of the row or column that
/// make the solver's technique true, and reports them.
library;

import 'dart:math';

import 'hint.dart';
import 'takuzu.dart';

/// The row and the column of [cell] on a board of [size], with their kind names
/// and the position of [cell] in them.
List<(String, int, List<int>, int)> _linesThrough(int cell, int size) {
  final row = cell ~/ size;
  final column = cell % size;
  return [
    ('row', row, [for (var c = 0; c < size; c++) row * size + c], column),
    ('column', column, [for (var r = 0; r < size; r++) r * size + column], row),
  ];
}

List<int> _sorted(Iterable<int> cells) => cells.toList()..sort();

/// The explanation of [takuzuHint] on [board], or null if logic is stuck.
HintExplanation? explainTakuzu(List<int> board) {
  final hint = takuzuHint(board);
  if (hint == null) return null;
  final size = sqrt(board.length).round();
  final cell = hint.cell;
  final value = hint.value;
  final other = 3 - value;
  final technique = TakuzuTechnique.values.firstWhere(
    (t) => t.label == hint.technique,
  );

  HintExplanation? found(
    String unit,
    int index,
    List<int> line, {
    required List<int> evidence,
    Map<String, Object> args = const {},
  }) => HintExplanation(
    technique: 'takuzu.${technique.name}',
    kind: HintKind.place,
    cell: cell,
    value: value,
    focus: line,
    evidence: _sorted(evidence),
    args: {'size': size, 'unit': unit, 'index': index, ...args},
  );

  for (final (unit, index, line, at) in _linesThrough(cell, size)) {
    bool has(int position, int symbol) =>
        position >= 0 && position < size && board[line[position]] == symbol;
    switch (technique) {
      case TakuzuTechnique.pairs:
        for (final step in [-1, 1]) {
          if (has(at + step, other) && has(at + 2 * step, other)) {
            return found(
              unit,
              index,
              line,
              evidence: [line[at + step], line[at + 2 * step]],
            );
          }
        }
      case TakuzuTechnique.sandwich:
        if (has(at - 1, other) && has(at + 1, other)) {
          return found(
            unit,
            index,
            line,
            evidence: [line[at - 1], line[at + 1]],
          );
        }
      case TakuzuTechnique.balance:
        final same = line.where((c) => board[c] == other).toList();
        if (same.length == size ~/ 2) {
          return found(unit, index, line, evidence: same);
        }
      case TakuzuTechnique.uniqueLines:
        final open = [
          for (var i = 0; i < size; i++)
            if (board[line[i]] == 0) i,
        ];
        if (open.length != 2 || open.first != at) break;
        // The two cells left must hold one symbol of each.
        if (line.where((c) => board[c] == value).length != size ~/ 2 - 1 ||
            line.where((c) => board[c] == other).length != size ~/ 2 - 1) {
          break;
        }
        for (var j = 0; j < size; j++) {
          final twin = [
            for (var i = 0; i < size; i++)
              unit == 'row' ? j * size + i : i * size + j,
          ];
          if (j == index || twin.any((c) => board[c] == 0)) continue;
          var same = true;
          for (var i = 0; i < size && same; i++) {
            if (!open.contains(i) && board[line[i]] != board[twin[i]]) {
              same = false;
            }
          }
          if (same &&
              board[twin[open[0]]] == other &&
              board[twin[open[1]]] == value) {
            return found(
              unit,
              index,
              line,
              evidence: [
                ...twin,
                for (final c in line)
                  if (board[c] != 0) c,
              ],
              args: {'twin': j},
            );
          }
        }
      case TakuzuTechnique.elimination:
        // Were [cell] the other symbol, the line would be forced into three
        // equal symbols in a row.
        final trial = [for (final c in line) board[c]];
        trial[at] = other;
        if (trial.where((v) => v == other).length != size ~/ 2) break;
        for (var i = 0; i < size; i++) {
          if (trial[i] == 0) trial[i] = value;
        }
        for (var i = 2; i < size; i++) {
          if (trial[i] == trial[i - 1] && trial[i] == trial[i - 2]) {
            return found(
              unit,
              index,
              line,
              evidence: [
                for (final c in line)
                  if (board[c] != 0) c,
              ],
            );
          }
        }
    }
  }
  return null;
}

/// The cells that break a rule together with the entry in [cell]: three equal
/// in a row with it, a row or column in which its symbol has more than its
/// share (all of that symbol's cells there), or a finished row or column that
/// equals another finished one (both lines). Empty if none.
List<int> takuzuClashes(List<int> board, int cell) {
  final size = sqrt(board.length).round();
  final symbol = board[cell];
  final out = <int>{};
  for (final (unit, index, line, at) in _linesThrough(cell, size)) {
    for (var start = max(0, at - 2); start <= at && start + 2 < size; start++) {
      if ([
        for (var i = 0; i < 3; i++) board[line[start + i]],
      ].every((v) => v == symbol)) {
        out.addAll(line.sublist(start, start + 3));
      }
    }
    final same = line.where((c) => board[c] == symbol).toList();
    if (same.length > size ~/ 2) out.addAll(same);
    if (line.every((c) => board[c] != 0)) {
      for (var j = 0; j < size; j++) {
        if (j == index) continue;
        final twin = [
          for (var i = 0; i < size; i++)
            unit == 'row' ? j * size + i : i * size + j,
        ];
        if (twin.every((c) => board[c] != 0) &&
            [
              for (var i = 0; i < size; i++) board[line[i]] == board[twin[i]],
            ].every((e) => e)) {
          out
            ..addAll(line)
            ..addAll(twin);
        }
      }
    }
  }
  return _sorted(out..remove(cell));
}
