/// What every kind of typed-in puzzle answers, and how its JSON is read.
library;

import 'search.dart';

abstract class AnyPuzzle {
  /// The entered cells that break a rule. [board] is what the player has on
  /// the puzzle, or null for the puzzle alone.
  List<int> conflicts(Object? board);

  /// `{status, solution}` for a puzzle without [conflicts].
  Map<String, Object?> solve(Budget budget);
}

Map<String, Object?> answer(String status, [Object? solution]) => {
  'status': status,
  'solution': solution,
};

/// The answer for what a search for two solutions [found].
Map<String, Object?> solved(List<List<int>> found) => found.isEmpty
    ? answer('none')
    : answer(found.length == 1 ? 'unique' : 'multiple', found.first);

/// [value] as [length] whole numbers from [least] to [most].
List<int> ints(Object? value, int length, int least, int most) {
  if (value is! List ||
      value.length != length ||
      value.any((v) => v is! int || v < least || v > most)) {
    throw const FormatException('not a board');
  }
  return List<int>.from(value);
}
