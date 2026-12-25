/// The Lights Out hint: one press of a shortest solution from the board as it
/// is. There is no deduction to tell, so it claims none.
library;

import 'hint.dart';
import 'lights_out.dart';

/// What each shown hint adds to the move count.
const lightsOutHintMoves = 2;

/// Null if [board] is already solved or cannot be.
HintExplanation? explainLightsOut(int board) {
  final presses = minimalPresses(board);
  if (presses == null || presses == 0) return null;
  return HintExplanation(
    technique: 'lightsout.shortest',
    kind: HintKind.place,
    cell: cellsOf(presses).first,
    value: 1,
    // The board it is about, so that it is not filled in on another one.
    args: {'size': lightsOutSize, 'board': board},
  );
}
