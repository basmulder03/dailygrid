import '../core/calendar_date.dart';
import '../core/puzzle.dart';

/// Why a difficulty cannot be opened yet.
class Lock {
  const Lock(Difficulty this.needs);

  /// The kind does not exist yet on this day.
  const Lock.notReleased() : needs = null;

  /// The difficulty to solve first; null if the puzzle is not released yet.
  final Difficulty? needs;

  String get message =>
      needs == null ? 'Not released yet' : 'Solve ${_name(needs!)} first';

  static String _name(Difficulty d) => switch (d) {
    Difficulty.easy => 'Easy',
    Difficulty.medium => 'Medium',
    Difficulty.hard => 'Hard',
  };
}

/// How many hard solves in a row decide the shortcut.
const shortcutSolves = 5;

/// One solved hard puzzle, as far as the shortcut cares.
class HardSolve {
  const HardSolve({
    required this.date,
    required this.solvedOn,
    required this.hints,
    required this.beaten,
    required this.rivals,
  });

  final CalendarDate date;

  /// The day it was solved; the puzzle's [date] may be long past.
  final CalendarDate solvedOn;

  /// Hints used; null counts as none.
  final int? hints;

  /// Rivals beaten and rivals in all, or null if not known.
  final int? beaten;
  final int? rivals;

  bool get meetsBar {
    final beaten = this.beaten;
    final rivals = this.rivals;
    return (hints ?? 0) == 0 &&
        beaten != null &&
        rivals != null &&
        rivals > 0 &&
        beaten * 2 >= rivals;
  }
}

/// Whether the last [shortcutSolves] hard solves (latest solved first, then
/// latest puzzle day) each beat half the rivals without hints. [solves] may be in any order.
bool unlockShortcut(Iterable<HardSolve> solves) {
  final recent = solves.toList()
    ..sort((a, b) {
      final bySolved = b.solvedOn.compareTo(a.solvedOn);
      return bySolved != 0 ? bySolved : b.date.compareTo(a.date);
    });
  return recent.length >= shortcutSolves &&
      recent.take(shortcutSolves).every((s) => s.meetsBar);
}

/// The lock on [difficulty], or null if it is open. Easy is always open; a
/// level opens once the one before it is solved, or at once with the
/// [shortcut]. A solved level stays open.
Lock? lockFor(
  Difficulty difficulty, {
  required bool Function(Difficulty) solved,
  required bool shortcut,
}) {
  if (difficulty == Difficulty.easy || shortcut || solved(difficulty)) {
    return null;
  }
  final before = Difficulty.values[difficulty.index - 1];
  return solved(before) ? null : Lock(before);
}
