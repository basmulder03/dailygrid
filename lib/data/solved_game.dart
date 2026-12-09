import '../core/puzzle.dart';
import '../core/registry.dart';

/// The finished board of a solved puzzle, for looking at only. It has no
/// storage, timer or moves, so there is nothing that could write.
///
/// Found by playing the engine's solution on fresh rules, so it needs no saved
/// board: a finished game keeps none.
PuzzleRules<M> solvedRules<P, M>(Daily<P, M> daily) {
  final rules = daily.kind.rules(daily.puzzle);
  final moves =
      entryFor(daily.date, daily.kind.registry).engine.solve(daily.puzzle) ??
      const [];
  for (final move in moves) {
    rules.apply(move);
  }
  return rules;
}
