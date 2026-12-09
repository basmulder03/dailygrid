import 'package:flutter/material.dart';

import '../core/puzzle.dart';

/// The widgets of one kind of puzzle.
abstract class PuzzleView<P, M> {
  const PuzzleView();

  PuzzleKind<P, M> get kind;

  /// The rules and goal in plain language, one paragraph each, for someone who
  /// has never seen the puzzle.
  List<String> get howTo;

  /// A small picture of a move, drawn with the board's cells. Shown in a
  /// dialog, so it must have an intrinsic width (no grid or list views).
  Widget example(BuildContext context);

  /// The playable board showing [rules], reporting each move to [onMove].
  Widget board(PuzzleRules<M> rules, ValueChanged<M> onMove);
}
