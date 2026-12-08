import 'package:flutter/material.dart';

import '../core/puzzle.dart';

/// The widgets of one kind of puzzle.
abstract class PuzzleView<P, M> {
  const PuzzleView();

  PuzzleKind<P, M> get kind;

  /// The playable board showing [rules], reporting each move to [onMove].
  Widget board(PuzzleRules<M> rules, ValueChanged<M> onMove);
}
