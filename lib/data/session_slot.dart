import '../core/puzzle.dart';
import 'progress_store.dart';

/// The puzzle a `GameSession` plays and where its progress is kept.
abstract interface class SessionSlot<P, M> {
  PuzzleKind<P, M> get kind;
  P get puzzle;

  /// The result of an earlier solve, or null.
  SolveResult? get result;

  /// The unfinished game, or null.
  SavedGame? load();

  void save(SavedGame game);

  /// Takes a solve, drops the saved game and returns the result to show.
  SolveResult finish(SolveResult solve);
}
