/// Explained hints: why the next cell can be filled in, as structured data.
///
/// Nothing here is text. The UI turns [HintExplanation.technique] and
/// [HintExplanation.args] into words (`lib/ui/hint_text.dart`), so that they
/// can be translated.
library;

import 'puzzle.dart';

enum HintKind {
  /// A cell that logic can fill in, and why.
  place,

  /// An entry on the board that cannot be right, and why. Nothing is filled.
  conflict,
}

class HintExplanation {
  const HintExplanation({
    required this.technique,
    required this.kind,
    required this.cell,
    required this.value,
    this.focus = const [],
    this.evidence = const [],
    this.eliminated = const [],
    this.args = const {},
  });

  /// Which reasoning this is, like `sudoku.hiddenSingle`, `takuzu.pairs`, or
  /// `conflict`. The text is chosen by it.
  final String technique;
  final HintKind kind;

  /// The cell the hint is about, and the symbol it gets (a place hint) or has
  /// (a conflict).
  final int cell;
  final int value;

  /// The cells the reasoning looks at: a row, column, box or region.
  final List<int> focus;

  /// The filled cells whose contents the reasoning uses.
  final List<int> evidence;

  /// For a step that rules possibilities out instead of filling a cell: the
  /// empty cells that lose a possibility ([focus] is where the pattern is,
  /// [evidence] the cells that make it up). [cell] and [value] are then the
  /// cell this leads to once the chain of such steps is followed.
  final List<int> eliminated;

  /// Numbers and short names the text needs: `unit`, `index`, `size`, ...
  final Map<String, Object> args;
}

/// Rules that explain hints. Every [PuzzleKind] whose [PuzzleKind.explainsHints]
/// is true returns rules of this type.
abstract interface class ExplainsHints {
  /// The explanation of the next hint on the board as it is now, or null if
  /// there is none. It changes nothing: a wrong entry is explained, never
  /// overwritten.
  HintExplanation? explainHint();

  /// Applies a place hint from [explainHint]: the cell gets its value and is
  /// locked. [MoveResult.ignored] if the board has changed since, or for a
  /// conflict.
  MoveResult fillHint(HintExplanation hint);
}
