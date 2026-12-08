/// Which generator version made which day.
library;

import 'calendar_date.dart';
import 'lights_out.dart';
import 'puzzle.dart';

/// The first playable day.
const CalendarDate launchDate = CalendarDate(2026, 12, 1);

class GeneratorEntry {
  const GeneratorEntry(this.effectiveFrom, this.version, this.engine);

  final CalendarDate effectiveFrom;
  final int version;
  final PuzzleEngine<LightsOutPuzzle> engine;
}

/// Append only. A new version takes effect on a later date; published entries and
/// their engines never change.
const List<GeneratorEntry> lightsOutRegistry = [
  GeneratorEntry(launchDate, 1, LightsOutV1()),
];

GeneratorEntry entryFor(
  CalendarDate date, [
  List<GeneratorEntry> registry = lightsOutRegistry,
]) => registry.lastWhere(
  (entry) => !entry.effectiveFrom.isAfter(date),
  orElse: () => throw ArgumentError.value(date, 'date', 'before launch'),
);

/// One day's puzzle and its simulated rivals.
class DailyPuzzle {
  DailyPuzzle._(this.date, this.difficulty, this.seed, this._entry)
    : puzzle = _entry.engine.generate(seed, difficulty);

  factory DailyPuzzle(CalendarDate date, Difficulty difficulty) {
    final entry = entryFor(date);
    final seed = 'dg1|lightsout|v${entry.version}|$date|${difficulty.name}';
    return DailyPuzzle._(date, difficulty, seed, entry);
  }

  final CalendarDate date;
  final Difficulty difficulty;
  final String seed;
  final GeneratorEntry _entry;
  final LightsOutPuzzle puzzle;

  List<RivalResult> rivals() => [
    for (var i = 0; i < LightsOutV1.rivalCount; i++)
      _entry.engine.simulateRival(puzzle, '$seed|rival|$i', i),
  ];
}
