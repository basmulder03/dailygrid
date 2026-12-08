/// The contract every puzzle implements.
library;

enum Difficulty { easy, medium, hard }

class RivalResult {
  const RivalResult({
    required this.name,
    required this.moves,
    required this.timeMs,
  });

  final String name;
  final int moves;
  final int timeMs;
}

abstract interface class PuzzleEngine<P> {
  /// The same [seed] and [difficulty] always give the same puzzle.
  P generate(String seed, Difficulty difficulty);

  /// Whether [moves], applied in order, solve [puzzle].
  bool validate(P puzzle, List<int> moves);

  /// An optimal list of moves, or null if [puzzle] cannot be solved.
  List<int>? solve(P puzzle);

  /// Simulated rival number [index] playing [puzzle], generated from [seed].
  RivalResult simulateRival(P puzzle, String seed, int index);
}
