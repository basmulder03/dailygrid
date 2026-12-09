/// Why Sudoku's next hint is right, worked out from the board.
///
/// The cell, the value and the technique come from [sudokuHint], which is
/// frozen (see CLAUDE.md). This file only finds the simplest reasoning that
/// proves that cell: a naked or hidden single from the digits on the board, or
/// else the harder technique the solver needed.
library;

import 'hint.dart';
import 'sudoku.dart';

final List<List<int>> _rows = [
  for (var r = 0; r < 9; r++) [for (var c = 0; c < 9; c++) r * 9 + c],
];
final List<List<int>> _columns = [
  for (var c = 0; c < 9; c++) [for (var r = 0; r < 9; r++) r * 9 + c],
];
final List<List<int>> _boxes = [
  for (var b = 0; b < 9; b++)
    [for (var i = 0; i < 9; i++) (b ~/ 3 * 3 + i ~/ 3) * 9 + b % 3 * 3 + i % 3],
];

/// The row, column and box of [cell], with their kind names.
List<(String, int, List<int>)> _unitsOf(int cell) => [
  ('row', cell ~/ 9, _rows[cell ~/ 9]),
  ('column', cell % 9, _columns[cell % 9]),
  (
    'box',
    cell ~/ 27 * 3 + cell % 9 ~/ 3,
    _boxes[cell ~/ 27 * 3 + cell % 9 ~/ 3],
  ),
];

/// The cells that share a row, column or box with [cell].
Set<int> sudokuPeers(int cell) =>
    {for (final (_, _, cells) in _unitsOf(cell)) ...cells}..remove(cell);

/// The digits that [cell] still allows, looking only at the filled cells that
/// share a row, column or box with it.
int _allowed(List<int> board, int cell) {
  var mask = 0x1ff;
  for (final peer in sudokuPeers(cell)) {
    if (board[peer] != 0) mask &= ~(1 << (board[peer] - 1));
  }
  return mask;
}

/// A filled peer of [cell] that holds [digit], or -1.
int _holder(List<int> board, int cell, int digit) {
  for (final peer in sudokuPeers(cell)) {
    if (board[peer] == digit) return peer;
  }
  return -1;
}

/// The explanation of [sudokuHint] on [board], or null if logic is stuck.
HintExplanation? explainSudoku(List<int> board) {
  final hint = sudokuHint(board);
  if (hint == null) return null;
  final cell = hint.cell;
  final digit = hint.value;
  HintExplanation make(
    String technique, {
    List<int> focus = const [],
    List<int> evidence = const [],
    Map<String, Object> args = const {},
  }) => HintExplanation(
    technique: 'sudoku.$technique',
    kind: HintKind.place,
    cell: cell,
    value: digit,
    focus: focus,
    evidence: evidence,
    args: {'size': 9, ...args},
  );

  // Naked single: the digits around the cell leave only one.
  if (_allowed(board, cell) == 1 << (digit - 1)) {
    final evidence = <int>[];
    for (var other = 1; other <= 9; other++) {
      if (other != digit) evidence.add(_holder(board, cell, other));
    }
    return make('nakedSingle', evidence: evidence);
  }

  // Hidden single: in a row, column or box, no other empty cell can hold it.
  for (final (name, index, unit) in _unitsOf(cell).reversed) {
    if (unit.any((c) => board[c] == digit)) continue;
    final evidence = <int>{};
    var only = true;
    for (final other in unit) {
      if (other == cell || board[other] != 0) continue;
      final holder = _holder(board, other, digit);
      if (holder < 0) {
        only = false;
        break;
      }
      evidence.add(holder);
    }
    if (only) {
      return make(
        'hiddenSingle',
        focus: unit,
        evidence: evidence.toList()..sort(),
        args: {'unit': name, 'index': index},
      );
    }
  }

  // Needs a harder technique, which only the solver can follow.
  final technique = SudokuTechnique.values.firstWhere(
    (t) => t.label == hint.technique,
    orElse: () => SudokuTechnique.nakedSingle,
  );
  return make(
    'advanced',
    evidence: [
      for (final peer in sudokuPeers(cell).toList()..sort())
        if (board[peer] != 0) peer,
    ],
    args: {'method': technique.name},
  );
}

/// The peers of [cell] holding the same digit.
List<int> sudokuClashes(List<int> board, int cell) => [
  for (final peer in sudokuPeers(cell).toList()..sort())
    if (board[peer] == board[cell]) peer,
];
