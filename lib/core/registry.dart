/// Which generator version made which day.
library;

import 'calendar_date.dart';
import 'lights_out.dart';
import 'lights_out_kind.dart';
import 'puzzle.dart';

/// The first playable day.
const CalendarDate launchDate = CalendarDate(2026, 12, 1);

class GeneratorEntry<P, M> {
  const GeneratorEntry(this.effectiveFrom, this.version, this.engine);

  final CalendarDate effectiveFrom;
  final int version;
  final PuzzleEngine<P, M> engine;
}

/// Append only. A new version takes effect on a later date; published entries and
/// their engines never change.
const List<GeneratorEntry<LightsOutPuzzle, int>> lightsOutRegistry = [
  GeneratorEntry(launchDate, 1, LightsOutV1()),
];

/// The entry of [registry] (Lights Out if omitted) in force on [date].
E entryFor<E extends GeneratorEntry<Object?, Object?>>(
  CalendarDate date, [
  List<E>? registry,
]) => (registry ?? lightsOutRegistry as List<E>).lastWhere(
  (entry) => !entry.effectiveFrom.isAfter(date),
  orElse: () => throw ArgumentError.value(date, 'date', 'before launch'),
);

/// One day's puzzle of one [kind] and its simulated rivals.
class Daily<P, M> {
  Daily(PuzzleKind<P, M> kind, CalendarDate date, Difficulty difficulty)
    : this._(kind, date, difficulty, entryFor(date, kind.registry));

  Daily._(this.kind, this.date, this.difficulty, this._entry)
    : seed = 'dg1|${kind.id}|v${_entry.version}|$date|${difficulty.name}' {
    puzzle = _entry.engine.generate(seed, difficulty);
  }

  final PuzzleKind<P, M> kind;
  final CalendarDate date;
  final Difficulty difficulty;
  final String seed;
  final GeneratorEntry<P, M> _entry;
  late final P puzzle;

  List<RivalResult> rivals() => [
    for (var i = 0; i < kind.rivalCount; i++)
      _entry.engine.simulateRival(puzzle, '$seed|rival|$i', i),
  ];
}

/// One day's Lights Out.
class DailyPuzzle extends Daily<LightsOutPuzzle, int> {
  DailyPuzzle(CalendarDate date, Difficulty difficulty)
    : super(lightsOutKind, date, difficulty);
}
