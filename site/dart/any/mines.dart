/// Typed-in Mines: what the numbers and the number of mines force. A board is
/// 1 for every cell the player flagged.
library;

import 'package:dailygrid/core/mines_solver.dart';

import 'puzzle.dart';
import 'search.dart';

class AnyMines extends AnyPuzzle {
  factory AnyMines(Map<Object?, Object?> input) {
    final width = input['width'];
    final height = input['height'];
    final mines = input['mines'];
    if (width is! int ||
        height is! int ||
        width < 1 ||
        width > 16 ||
        height < 1 ||
        height > 16 ||
        mines is! int ||
        mines < 0 ||
        mines > width * height) {
      throw const FormatException('not a Mines board');
    }
    // -1 for a hidden cell, else its number.
    final view = ints(input['view'], width * height, minesHidden, 8);
    return AnyMines._(width, mines, view);
  }

  AnyMines._(this.width, this.mines, this.view);

  final int width;
  final int mines;
  final List<int> view;

  List<int> _hiddenAround(int cell) => [
    for (final n in neighbours(cell, width, view.length))
      if (view[n] == minesHidden) n,
  ];

  /// Numbers with too few hidden cells or too many flags around them, with
  /// those flags; all flags if there are more than there are mines.
  @override
  List<int> conflicts(Object? board) {
    final flags = board == null
        ? List.filled(view.length, 0)
        : ints(board, view.length, 0, 1);
    final flagged = [
      for (var cell = 0; cell < view.length; cell++)
        if (view[cell] == minesHidden && flags[cell] == 1) cell,
    ];
    final out = <int>{if (flagged.length > mines) ...flagged};
    for (var cell = 0; cell < view.length; cell++) {
      if (view[cell] == minesHidden) continue;
      final hidden = _hiddenAround(cell);
      final marked = hidden.where(flagged.contains).toList();
      if (hidden.length < view[cell]) out.add(cell);
      if (marked.length > view[cell]) out.addAll([cell, ...marked]);
    }
    return out.toList()..sort();
  }

  /// The solution is `{safe, mines, guess}`: the hidden cells that are the
  /// same in every layout, and whether no safe cell is left to open without
  /// guessing. `unique` if every hidden cell is forced.
  @override
  Map<String, Object?> solve(Budget budget) {
    final hidden = [
      for (var cell = 0; cell < view.length; cell++)
        if (view[cell] == minesHidden) cell,
    ];
    final clues = [
      for (var cell = 0; cell < view.length; cell++)
        if (view[cell] != minesHidden) (_hiddenAround(cell), view[cell]),
    ];
    // The hidden cells next to a number. The others only matter by how many
    // mines they take.
    final near = {for (final (cells, _) in clues) ...cells}.toList()..sort();
    final others = hidden.length - near.length;
    final at = {for (var i = 0; i < near.length; i++) near[i]: i};
    final numbers = <Sum>[
      for (final (cells, n) in clues)
        (cells: [for (final c in cells) at[c]!], least: n, most: n),
    ];
    final all = List.generate(near.length, (i) => i);

    /// A layout of [near] with [least] to [most] mines, [pinned] as given.
    List<int>? layout(int least, int most, [(int, int)? pinned]) {
      final sums = [...numbers, (cells: all, least: least, most: most)];
      final domains = List.filled(near.length, 3);
      if (pinned != null) domains[pinned.$1] = 1 << pinned.$2;
      final found = search(
        domains,
        (d) => narrowSums(sums, d),
        budget,
        limit: 1,
      );
      return found.isEmpty ? null : found.first;
    }

    final least = mines - others;
    final first = layout(least, mines);
    if (first == null) return answer('none');
    // Bit 0: seen safe. Bit 1: seen as a mine.
    final seen = [for (final v in first) 1 << v];
    for (var i = 0; i < near.length; i++) {
      for (var v = 0; v <= 1; v++) {
        if (seen[i] & 1 << v != 0) continue;
        final other = layout(least, mines, (i, v));
        if (other == null) continue;
        for (var j = 0; j < near.length; j++) {
          seen[j] |= 1 << other[j];
        }
      }
    }
    if (others > 0) {
      // A cell away from the numbers can be a mine if some layout leaves one
      // over, and safe if some layout does not need them all.
      final canMine = layout(least, mines - 1) != null;
      final canSafe = layout(least + 1, mines) != null;
      for (final cell in hidden) {
        if (at.containsKey(cell)) continue;
        at[cell] = seen.length;
        seen.add((canSafe ? 1 : 0) | (canMine ? 2 : 0));
      }
    }
    final safe = [
      for (final cell in hidden)
        if (seen[at[cell]!] == 1) cell,
    ];
    final mined = [
      for (final cell in hidden)
        if (seen[at[cell]!] == 2) cell,
    ];
    final open = safe.length + mined.length < hidden.length;
    return answer(open ? 'multiple' : 'unique', {
      'safe': safe,
      'mines': mined,
      'guess': open && safe.isEmpty,
    });
  }
}
