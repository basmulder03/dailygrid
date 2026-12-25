/// The cast of recurring rivals (issue #45). Dormant: nothing shows it before
/// [castFrom] gets a real date. The frozen engines' own rivals are untouched.
library;

import 'calendar_date.dart';
import 'lights_out.dart';
import 'prng.dart';
import 'puzzle.dart';
import 'registry.dart';

/// The first day of the cast; the year 9999 means not scheduled yet.
const CalendarDate castFrom = CalendarDate(9999, 1, 1);

/// The cast version in force on [date], or null for the engines' own rivals.
int? castVersionOn(CalendarDate date, {CalendarDate from = castFrom}) =>
    date.isBefore(from) ? null : 1;

/// How one rival plays. All percentages are of time: lower is faster.
class CastProfile {
  const CastProfile({
    required this.speedPct,
    required this.slipPermille,
    required this.hintPermille,
    this.affinity = const {},
  });

  final int speedPct;

  /// Chance of a mistake, and of taking a hint, at each step.
  final int slipPermille;
  final int hintPermille;

  /// A further time percentage by `PuzzleKind.id`; a missing kind is 100. In
  /// Lights Out it also scales the slip and hint chances.
  final Map<String, int> affinity;
}

const List<CastProfile> castProfiles = [
  CastProfile(
    speedPct: 66,
    slipPermille: 22,
    hintPermille: 2,
    affinity: {'sudoku': 90, 'lightsout': 112},
  ),
  CastProfile(
    speedPct: 74,
    slipPermille: 4,
    hintPermille: 3,
    affinity: {'takuzu': 88, 'bridges': 112},
  ),
  CastProfile(
    speedPct: 82,
    slipPermille: 15,
    hintPermille: 12,
    affinity: {'crowns': 88, 'mines': 112},
  ),
  CastProfile(
    speedPct: 88,
    slipPermille: 2,
    hintPermille: 1,
    affinity: {'mines': 88, 'sudoku': 115},
  ),
  CastProfile(
    speedPct: 94,
    slipPermille: 28,
    hintPermille: 6,
    affinity: {'lightsout': 85, 'crowns': 112},
  ),
  CastProfile(
    speedPct: 98,
    slipPermille: 8,
    hintPermille: 20,
    affinity: {'bridges': 88, 'takuzu': 112},
  ),
  CastProfile(
    speedPct: 102,
    slipPermille: 12,
    hintPermille: 0,
    affinity: {'sudoku': 88, 'mines': 115},
  ),
  CastProfile(
    speedPct: 108,
    slipPermille: 1,
    hintPermille: 8,
    affinity: {'takuzu': 90, 'lightsout': 115},
  ),
  CastProfile(
    speedPct: 115,
    slipPermille: 18,
    hintPermille: 4,
    affinity: {'crowns': 90, 'bridges': 112},
  ),
  CastProfile(
    speedPct: 124,
    slipPermille: 6,
    hintPermille: 25,
    affinity: {'mines': 88, 'takuzu': 110},
  ),
  CastProfile(
    speedPct: 138,
    slipPermille: 3,
    hintPermille: 5,
    affinity: {'lightsout': 88, 'sudoku': 112},
  ),
  CastProfile(
    speedPct: 155,
    slipPermille: 32,
    hintPermille: 30,
    affinity: {'bridges': 90, 'crowns': 112},
  ),
];

/// The whole cast playing [daily], in the order of [castProfiles]; `names[i]`
/// plays as profile `i`. Integer arithmetic only.
List<RivalResult> castRivals<P, M>(Daily<P, M> daily, List<String> names) {
  if (names.length != castProfiles.length) {
    throw ArgumentError.value(names, 'names', 'one per cast profile');
  }
  // The middle V1 rival on a seed of its own: how long this puzzle takes.
  final base = entryFor(
    daily.date,
    daily.kind.registry,
  ).engine.simulateRival(daily.puzzle, '${daily.seed}|cast1|base', 2);
  return [
    for (var i = 0; i < names.length; i++) _play(daily, base, i, names[i]),
  ];
}

int _sixth(int x) => x * x * x * x * x * x;

RivalResult _play<P, M>(
  Daily<P, M> daily,
  RivalResult base,
  int index,
  String name,
) {
  final profile = castProfiles[index];
  // Form holds for the whole day; everything else differs per puzzle.
  final form =
      90 + Xoshiro128.fromSeed('cast1|form|${daily.date}|$index').nextInt(21);
  final random = Xoshiro128.fromSeed('${daily.seed}|cast1|$index');
  final noise = 95 + random.nextInt(11);
  final time =
      base.timeMs *
      profile.speedPct ~/
      100 *
      (profile.affinity[daily.kind.id] ?? 100) ~/
      100 *
      form ~/
      100 *
      noise ~/
      100;

  final puzzle = daily.puzzle;
  // Mines does not count a mistake as a move; the other grids do.
  final movesPerMistake = daily.kind.id == 'mines' ? 0 : 1;
  final steps = puzzle is LightsOutPuzzle
      ? puzzle.optimum
      : base.moves - movesPerMistake * base.mistakes;
  // Lights Out has few moves; its V1 rivals slip five times as often per move.
  final scale = puzzle is LightsOutPuzzle ? 5 : 1;
  // Lights Out ranks by moves before time, so its affinity has to show in the
  // moves; the sixth power outweighs the differences between the base rates.
  var slip = profile.slipPermille * scale;
  var hint = profile.hintPermille * scale;
  if (puzzle is LightsOutPuzzle) {
    final affinity = profile.affinity[daily.kind.id] ?? 100;
    slip = slip * _sixth(affinity) ~/ _sixth(100);
    hint = hint * _sixth(affinity) ~/ _sixth(100);
  }
  var mistakes = 0;
  var hints = 0;
  for (var step = 0; step < steps; step++) {
    if (random.nextInt(1000) < slip) mistakes++;
    if (random.nextInt(1000) < hint) hints++;
  }

  // As in V1, Lights Out shows slips and hints only as two extra moves each.
  if (puzzle is LightsOutPuzzle) {
    return RivalResult(
      name: name,
      moves: steps + 2 * mistakes + 2 * hints,
      timeMs: time,
    );
  }
  return RivalResult(
    name: name,
    moves: steps + movesPerMistake * mistakes,
    timeMs: time,
    mistakes: mistakes,
    hints: hints,
  );
}
