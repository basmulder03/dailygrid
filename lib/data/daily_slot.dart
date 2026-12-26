import '../core/puzzle.dart';
import '../core/registry.dart';
import 'app_model.dart';
import 'progress_store.dart';
import 'session_slot.dart';

/// A day's puzzle: progress by date, ranked against the rivals.
class DailySlot<P, M> implements SessionSlot<P, M> {
  DailySlot(this.model, this.daily);

  final AppModel model;
  final Daily<P, M> daily;

  @override
  PuzzleKind<P, M> get kind => daily.kind;

  @override
  P get puzzle => daily.puzzle;

  @override
  SolveResult? get result =>
      model.result(daily.date, daily.difficulty, kind: kind);

  @override
  SavedGame? load() =>
      model.store.savedGame(daily.date, daily.difficulty, kind: kind);

  @override
  void save(SavedGame game) =>
      model.store.saveGame(daily.date, daily.difficulty, game, kind: kind);

  @override
  SolveResult finish(SolveResult solve) {
    final date = daily.date;
    final difficulty = daily.difficulty;
    final penalised = kind.ranking == Ranking.timeWithPenalties;
    var beaten = 0;
    var rivalCount = 0;
    final cast = model.castOn(date);
    // Only the hard results count towards the unlock shortcut.
    if (difficulty == Difficulty.hard) {
      final rivals = model.rivalsFor(daily, cast);
      final you = RivalResult(
        name: 'You',
        moves: solve.moves,
        timeMs: solve.elapsedMs,
        mistakes: penalised ? solve.mistakes ?? 0 : 0,
        hints: penalised ? solve.hints ?? 0 : 0,
      );
      rivalCount = rivals.length;
      beaten = rivals.where((r) => kind.ranking.compare(you, r) < 0).length;
    }
    final ranked = SolveResult(
      moves: solve.moves,
      elapsedMs: solve.elapsedMs,
      solvedOn: solve.solvedOn,
      mistakes: solve.mistakes,
      hints: solve.hints,
      rivalsBeaten: rivalCount > 0 ? beaten : null,
      rivalCount: rivalCount > 0 ? rivalCount : null,
      cast: cast,
    );
    // SharedPreferences updates its cache at once, so later reads are current.
    model.store.recordResult(date, difficulty, ranked, kind: kind);
    model.store.clearGame(date, difficulty, kind: kind);
    return ranked;
  }
}
