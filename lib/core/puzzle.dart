/// The contract every puzzle implements.
library;

import 'calendar_date.dart';
import 'registry.dart';

enum Difficulty { easy, medium, hard }

class RivalResult {
  const RivalResult({
    required this.name,
    required this.moves,
    required this.timeMs,
    this.mistakes = 0,
    this.hints = 0,
  });

  final String name;
  final int moves;
  final int timeMs;
  final int mistakes;
  final int hints;
}

abstract interface class PuzzleEngine<P, M> {
  /// The same [seed] and [difficulty] always give the same puzzle.
  P generate(String seed, Difficulty difficulty);

  /// Whether [moves], applied in order, solve [puzzle].
  bool validate(P puzzle, List<M> moves);

  /// An optimal list of moves, or null if [puzzle] cannot be solved.
  List<M>? solve(P puzzle);

  /// Simulated rival number [index] playing [puzzle], generated from [seed].
  RivalResult simulateRival(P puzzle, String seed, int index);
}

/// How a scoreboard orders results.
enum Ranking {
  /// Fewer moves, then less time: for puzzles with an optimum.
  movesThenTime,

  /// Time plus a penalty per mistake and per hint.
  timeWithPenalties;

  static const int mistakePenaltyMs = 20000;
  static const int hintPenaltyMs = 60000;

  static int _penalised(RivalResult r) =>
      r.timeMs + r.mistakes * mistakePenaltyMs + r.hints * hintPenaltyMs;

  /// Negative if [a] ranks above [b].
  int compare(RivalResult a, RivalResult b) => switch (this) {
    movesThenTime =>
      a.moves != b.moves
          ? a.moves.compareTo(b.moves)
          : a.timeMs.compareTo(b.timeMs),
    timeWithPenalties => _penalised(a).compareTo(_penalised(b)),
  };
}

/// What a move did.
enum MoveResult {
  /// Nothing changed; it does not count.
  ignored,
  applied,

  /// Applied as part of the move before it; it does not count again.
  continued,

  /// Applied or refused, and counted as a mistake.
  mistake,

  /// A hint was given.
  hint,
}

/// A board and its undo history as JSON values.
class SavedBoard {
  const SavedBoard(this.board, this.history);

  final Object board;
  final List<Object> history;
}

/// The board of one attempt and the rules for changing it. Time, move, mistake
/// and hint counts are kept by the caller.
abstract interface class PuzzleRules<M> {
  bool get solved;
  bool get canUndo;

  MoveResult apply(M move);

  /// Takes back the last move; false if there was nothing to take back.
  bool undo();

  /// Back to the starting board.
  void restart();

  SavedBoard encode();

  /// Takes over a board from [PuzzleKind.decodeBoard].
  void restore(SavedBoard saved);
}

/// Rules that count a wrong entry only once it has been left to stand. Their
/// [PuzzleRules.apply] never returns [MoveResult.mistake], and `encode` keeps
/// the pending entry; `undo` and `restart` drop it.
abstract interface class DefersMistakes<M> {
  /// False if these rules count at once after all; the rest then does nothing.
  bool get deferred;

  /// What [move] acts on, such as its cell.
  int targetOf(M move);

  /// Counts the pending entry if it still breaks a rule, unless [keep] is its
  /// target. True if that newly counts a mistake.
  bool settle({int? keep});
}

/// Everything about one kind of puzzle that is not a widget.
abstract class PuzzleKind<P, M> {
  const PuzzleKind();

  /// Used in seeds and storage keys: never change it.
  String get id;
  String get title;

  /// One line saying what to do.
  String get goal;

  /// Generator versions, append only.
  List<GeneratorEntry<P, M>> get registry;

  /// The first day this kind is offered: that of its first generator version.
  CalendarDate get firstDate => registry.first.effectiveFrom;

  /// Whether this kind has no release date yet, only the placeholder in the
  /// year 9999: the app shows it nowhere.
  bool get unscheduled => firstDate.year == 9999;

  /// Whether [date] is a day of the app on which this kind does not exist yet:
  /// after [launchDate], before [firstDate]. Never true for a kind that starts
  /// at launch.
  bool withheldOn(CalendarDate date) =>
      !date.isBefore(launchDate) && date.isBefore(firstDate);

  int get rivalCount;

  /// Whether generating takes too long for the UI thread.
  bool get generatesInBackground => false;

  Ranking get ranking;

  /// Whether a hint explains itself: true means [rules] returns an
  /// `ExplainsHints` (see `hint.dart`). Every new puzzle must say, and a
  /// puzzle with hints must explain them.
  bool get explainsHints;

  PuzzleRules<M> rules(P puzzle);

  /// Reads the JSON values of a saved game. Throws if they are not valid.
  SavedBoard decodeBoard(Object? board, Object? history);

  /// The puzzle as JSON values for the on-device cache, or null if this kind is
  /// not cached. Only what [decodePuzzle] cannot work out again.
  Object? encodePuzzle(P puzzle) => null;

  /// Rebuilds a puzzle from [encodePuzzle], checking everything. Throws if the
  /// values are not a valid puzzle of [difficulty].
  P decodePuzzle(Object? json, Difficulty difficulty) =>
      throw UnsupportedError('$id puzzles are not cached');

  /// A line about the best possible solve, if there is such a thing.
  String? optimumLine(P puzzle) => null;
}
