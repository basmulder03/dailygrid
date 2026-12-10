/// Which generator version made which day.
library;

import 'bridges.dart';
import 'calendar_date.dart';
import 'crowns.dart';
import 'grid.dart';
import 'lights_out.dart';
import 'lights_out_kind.dart';
import 'mines.dart';
import 'puzzle.dart';
import 'sudoku.dart';
import 'takuzu.dart';

/// The first playable day.
const CalendarDate launchDate = CalendarDate(2026, 12, 1);

/// The first day Crowns is offered; earlier days never have it.
const CalendarDate crownsReleaseDate = launchDate;

/// The first day Bridges is offered; earlier days never have it.
const CalendarDate bridgesReleaseDate = launchDate;

/// The first day Mines is offered; earlier days never have it.
const CalendarDate minesReleaseDate = launchDate;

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

/// Append only, as above.
const List<GeneratorEntry<SudokuPuzzle, GridMove>> sudokuRegistry = [
  GeneratorEntry(launchDate, 1, SudokuV1()),
];

/// Append only, as above.
const List<GeneratorEntry<TakuzuPuzzle, GridMove>> takuzuRegistry = [
  GeneratorEntry(launchDate, 1, TakuzuV1()),
];

/// Append only, as above. Crowns appears from [crownsReleaseDate] only: it is
/// never made, offered or counted for an earlier day.
const List<GeneratorEntry<CrownsPuzzle, GridMove>> crownsRegistry = [
  GeneratorEntry(crownsReleaseDate, 1, CrownsV1()),
];

/// Append only, as above. Bridges appears from [bridgesReleaseDate] only.
const List<GeneratorEntry<BridgesPuzzle, BridgeMove>> bridgesRegistry = [
  GeneratorEntry(bridgesReleaseDate, 1, BridgesV1()),
];

/// Append only, as above. Mines appears from [minesReleaseDate] only.
const List<GeneratorEntry<MinesPuzzle, GridMove>> minesRegistry = [
  GeneratorEntry(minesReleaseDate, 1, MinesV1()),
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
  /// Generates the puzzle, unless it was already [generated] elsewhere.
  Daily(
    PuzzleKind<P, M> kind,
    CalendarDate date,
    Difficulty difficulty, {
    P? generated,
  }) : this._(kind, date, difficulty, entryFor(date, kind.registry), generated);

  Daily._(this.kind, this.date, this.difficulty, this._entry, P? generated)
    : seed = 'dg1|${kind.id}|v${_entry.version}|$date|${difficulty.name}' {
    puzzle = generated ?? _entry.engine.generate(seed, difficulty);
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
