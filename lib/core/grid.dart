/// What the grid puzzles with one solution (Sudoku, Takuzu) have in common.
///
/// A board is a row-major list of cells; 0 is empty, 1 and up are the symbols.
library;

enum GridAction { enter, note, hint, fill, cross }

class GridMove {
  /// Writes [value] into [cell]; 0 erases it.
  const GridMove.enter(this.cell, this.value)
    : action = GridAction.enter,
      join = false;

  /// Adds or removes the pencil note [value] of [cell].
  const GridMove.note(this.cell, this.value)
    : action = GridAction.note,
      join = false;

  /// Asks for the next cell.
  const GridMove.hint()
    : action = GridAction.hint,
      cell = 0,
      value = 0,
      join = false;

  /// Fills [cell] with [value] as a hint that was explained first: it is
  /// locked like any hinted cell. Only valid when [value] is its solution.
  const GridMove.fill(this.cell, this.value)
    : action = GridAction.fill,
      join = false;

  /// Sets ([value] 1) or removes (0) the pencil note 1 of the empty [cell],
  /// as part of a swipe. With [join] it is one move and one undo step with the
  /// cross before it.
  const GridMove.cross(this.cell, this.value, {this.join = false})
    : action = GridAction.cross;

  final GridAction action;
  final int cell;
  final int value;
  final bool join;
}

/// The next cell a logic solver would fill, and the hardest technique it needs
/// to get there.
class GridHint {
  const GridHint(this.cell, this.value, this.technique);

  final int cell;
  final int value;
  final String technique;
}
