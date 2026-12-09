import 'package:flutter/material.dart';

import '../core/puzzle.dart';
import 'play_helper.dart';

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

  /// Whether the board puts undo and restart on its own action row (see
  /// `GameActions`), so the game screen shows none.
  bool get hostsGameActions => false;

  /// The play helpers of this puzzle, each switchable in the settings.
  List<PlayHelper> get helpers => const [];

  /// The playable board showing [rules], reporting each move to [onMove].
  /// [isOn] tells whether a helper of [helpers] is switched on.
  Widget board(
    PuzzleRules<M> rules,
    ValueChanged<M> onMove,
    bool Function(PlayHelper helper) isOn,
  );
}
