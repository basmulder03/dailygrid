/// Why Sudoku's next hint is right, worked out from the board.
///
/// The candidates are worked out here from the board (the frozen solver of
/// sudoku.dart, see CLAUDE.md, is only asked when these techniques give out).
/// The simplest reasoning wins: naked or hidden single, then pointing,
/// claiming, naked pairs and triples as elimination steps until a cell can be
/// placed.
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

/// Digits of a candidate mask, ascending.
List<int> _digits(int mask) => [
  for (var d = 1; d <= 9; d++)
    if (mask & (1 << (d - 1)) != 0) d,
];

int _count(int mask) => _digits(mask).length;

final List<List<int>> _units = [..._rows, ..._columns, ..._boxes];

/// A naked or hidden single on the candidates [cand] (0 where filled), or
/// null. Returns (cell, digit, unit index or -1 for naked).
(int, int, int)? _single(List<int> board, List<int> cand) {
  for (var cell = 0; cell < 81; cell++) {
    if (board[cell] == 0 && _count(cand[cell]) == 1) {
      return (cell, _digits(cand[cell]).first, -1);
    }
  }
  for (var u = 0; u < _units.length; u++) {
    for (var d = 1; d <= 9; d++) {
      if (_units[u].any((c) => board[c] == d)) continue;
      final at = [
        for (final c in _units[u])
          if (board[c] == 0 && cand[c] & (1 << (d - 1)) != 0) c,
      ];
      if (at.length == 1) return (at.first, d, u);
    }
  }
  return null;
}

class _Step {
  const _Step(this.technique, this.focus, this.pattern, this.digits, this.cut);

  final String technique;
  final List<int> focus;
  final List<int> pattern;
  final List<int> digits;

  /// Cells that lose digits, with the mask each loses.
  final Map<int, int> cut;
}

/// The eliminations on [cand], simplest first: pointing, claiming, then naked
/// pairs and triples. Each removes something that is not in [banned] (the
/// digits per cell that must stay).
Iterable<_Step> _eliminations(
  List<int> board,
  List<int> cand,
  List<int> banned,
) sync* {
  int bit(int d) => 1 << (d - 1);
  Map<int, int> cutting(Iterable<int> cells, int mask, Set<int> keep) => {
    for (final c in cells)
      if (board[c] == 0 &&
          !keep.contains(c) &&
          cand[c] & mask & ~banned[c] != 0)
        c: cand[c] & mask & ~banned[c],
  };
  // Pointing (box to line) and claiming (line to box).
  for (final claiming in [false, true]) {
    final from = claiming ? [..._rows, ..._columns] : _boxes;
    final to = claiming ? _boxes : [..._rows, ..._columns];
    for (final unit in from) {
      for (var d = 1; d <= 9; d++) {
        final at = [
          for (final c in unit)
            if (board[c] == 0 && cand[c] & bit(d) != 0) c,
        ];
        if (at.length < 2) continue;
        for (final other in to) {
          if (!at.every(other.contains)) continue;
          final cut = cutting(other, bit(d), at.toSet());
          if (cut.isNotEmpty) {
            yield _Step(claiming ? 'claiming' : 'pointing', unit, at, [d], cut);
          }
        }
      }
    }
  }
  // Naked pairs, then triples: k cells of a unit sharing only k digits.
  for (final k in [2, 3]) {
    for (final unit in _units) {
      final open = [
        for (final c in unit)
          if (board[c] == 0 && _count(cand[c]) <= k) c,
      ];
      for (var a = 0; a < open.length; a++) {
        for (var b = a + 1; b < open.length; b++) {
          for (
            var e = k == 2 ? b : b + 1;
            e < (k == 2 ? b + 1 : open.length);
            e++
          ) {
            final cells = k == 2
                ? [open[a], open[b]]
                : [open[a], open[b], open[e]];
            final mask = cells.fold(0, (m, c) => m | cand[c]);
            if (_count(mask) != k) continue;
            final cut = cutting(unit, mask, cells.toSet());
            if (cut.isNotEmpty) {
              yield _Step(
                k == 2 ? 'nakedPair' : 'nakedTriple',
                unit,
                cells,
                _digits(mask),
                cut,
              );
            }
          }
        }
      }
    }
  }
}

/// Follows the simplest eliminations on [cand] until a single turns up, which
/// it returns, or null if they give out first. [banned] digits stay.
(int, int, int)? _chain(List<int> board, List<int> cand, List<int> banned) {
  final work = List.of(cand);
  for (var guard = 0; guard < 400; guard++) {
    final single = _single(board, work);
    if (single != null) return single;
    final step = _eliminations(board, work, banned).firstOrNull;
    if (step == null) return null;
    step.cut.forEach((c, mask) => work[c] &= ~mask);
  }
  return null;
}

List<int> _candidates(List<int> board) => [
  for (var c = 0; c < 81; c++) board[c] == 0 ? _allowed(board, c) : 0,
];

/// Whether the chain of eliminations still ends in the placement of [hint]
/// when the options that its elimination step removes are kept (for the
/// tests of an elimination hint: it should not).
bool sudokuReachesWithout(List<int> board, HintExplanation hint) {
  final cand = _candidates(board);
  final mask = [
    for (final d in '${hint.args['digits']}'.split(', '))
      1 << (int.parse(d) - 1),
  ].fold(0, (a, b) => a | b);
  final banned = [
    for (var c = 0; c < 81; c++) hint.eliminated.contains(c) ? mask : 0,
  ];
  final single = _chain(board, cand, banned);
  return single != null && single.$1 == hint.cell && single.$2 == hint.value;
}

/// The explanation of the next hint on [board]: the simplest placement there
/// is, or else the elimination step that the placement at the end of the
/// chain of eliminations needs (without its removals the chain no longer
/// reaches that placement). Its [HintExplanation.cell] and value are where
/// that chain ends. Candidates are worked out from the board here; the frozen
/// solver only supplies the answer for a board that these techniques cannot
/// follow or where no single step is needed.
HintExplanation? explainSudoku(List<int> board) {
  final cand = _candidates(board);
  HintExplanation make(
    String technique,
    int cell,
    int digit, {
    List<int> focus = const [],
    List<int> evidence = const [],
    List<int> eliminated = const [],
    Map<String, Object> args = const {},
  }) => HintExplanation(
    technique: 'sudoku.$technique',
    kind: HintKind.place,
    cell: cell,
    value: digit,
    focus: focus,
    evidence: evidence,
    eliminated: eliminated,
    args: {'size': 9, ...args},
  );

  final direct = _single(board, cand);
  if (direct != null) {
    final (cell, digit, u) = direct;
    if (u < 0) {
      return make(
        'nakedSingle',
        cell,
        digit,
        evidence: [
          for (var other = 1; other <= 9; other++)
            if (other != digit) _holder(board, cell, other),
        ],
      );
    }
    final unit = _units[u];
    final evidence = <int>{};
    for (final other in unit) {
      if (other != cell && board[other] == 0) {
        evidence.add(_holder(board, other, digit));
      }
    }
    return make(
      'hiddenSingle',
      cell,
      digit,
      focus: unit,
      evidence: evidence.toList()..sort(),
      args: {
        'unit': const ['row', 'column', 'box'][u ~/ 9],
        'index': u % 9,
      },
    );
  }
  final none = List.filled(81, 0);
  final target = _chain(board, cand, none);
  if (target != null) {
    final (cell, digit, _) = target;
    // The first step on the board that the placement cannot do without.
    for (final step in _eliminations(board, cand, none)) {
      final banned = [for (var c = 0; c < 81; c++) step.cut[c] ?? 0];
      final single = _chain(board, cand, banned);
      if (single == null || single.$1 != cell || single.$2 != digit) {
        return make(
          step.technique,
          cell,
          digit,
          focus: step.focus,
          evidence: step.pattern,
          eliminated: step.cut.keys.toList()..sort(),
          args: {'digits': step.digits.join(', ')},
        );
      }
    }
  }
  // Beyond singles, pointing, claiming and naked pairs and triples.
  final hint = sudokuHint(board);
  if (hint == null) return null;
  return make(
    'beyond',
    hint.cell,
    hint.value,
    evidence: [
      for (final peer in sudokuPeers(hint.cell).toList()..sort())
        if (board[peer] != 0) peer,
    ],
  );
}

/// The peers of [cell] holding the same digit.
List<int> sudokuClashes(List<int> board, int cell) => [
  for (final peer in sudokuPeers(cell).toList()..sort())
    if (board[peer] == board[cell]) peer,
];
