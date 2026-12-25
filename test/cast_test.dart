import 'package:dailygrid/core/bridges_kind.dart';
import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/cast.dart';
import 'package:dailygrid/core/crowns_kind.dart';
import 'package:dailygrid/core/lights_out.dart';
import 'package:dailygrid/core/lights_out_kind.dart';
import 'package:dailygrid/core/mines_kind.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/core/sudoku_kind.dart';
import 'package:dailygrid/core/takuzu_kind.dart';
import 'package:flutter_test/flutter_test.dart';

final names = [for (var i = 0; i < 12; i++) 'R$i'];

const List<PuzzleKind<Object?, Object?>> kinds = [
  lightsOutKind,
  sudokuKind,
  takuzuKind,
  crownsKind,
  bridgesKind,
  minesKind,
];

List<(String, int, int, int, int)> rows(List<RivalResult> results) => [
  for (final r in results) (r.name, r.moves, r.timeMs, r.mistakes, r.hints),
];

void main() {
  // Generated once and shared: 30 days of every kind.
  late final Map<String, List<(Daily<Object?, Object?>, List<RivalResult>)>>
  played;
  setUpAll(() {
    played = {
      for (final kind in kinds)
        kind.id: [
          for (var day = 0; day < 30; day++)
            () {
              final date = launchDate.addDays(day);
              final daily = Daily(kind, date, Difficulty.easy);
              return (daily, castRivals(daily, names));
            }(),
        ],
    };
  });

  test('castVersionOn', () {
    expect(castVersionOn(launchDate), isNull);
    expect(castVersionOn(castFrom.addDays(-1)), isNull);
    expect(castVersionOn(castFrom), 1);
    const from = CalendarDate(2027, 3, 1);
    expect(castVersionOn(from.addDays(-1), from: from), isNull);
    expect(castVersionOn(from, from: from), 1);
    expect(castVersionOn(from.addDays(1), from: from), 1);
  });

  test('twelve distinct profiles around a median speed of 100', () {
    expect(castProfiles, hasLength(12));
    final skills = {
      for (final p in castProfiles)
        (p.speedPct, p.slipPermille, p.hintPermille),
    };
    expect(skills, hasLength(12));
    final speeds = [for (final p in castProfiles) p.speedPct]..sort();
    expect((speeds[5] + speeds[6]) / 2, closeTo(100, 2));
  });

  test('deterministic, with the names passed through', () {
    for (final kind in kinds) {
      for (final (daily, results) in played[kind.id]!.take(3)) {
        expect(rows(castRivals(daily, names)), rows(results));
        expect([for (final r in results) r.name], names);
      }
    }
    final daily = played['sudoku']!.first.$1;
    expect(() => castRivals(daily, ['Solo']), throwsArgumentError);
  });

  test('pinned results', () {
    List<(int, int, int, int)> of(
      PuzzleKind<Object?, Object?> kind,
      String date,
      Difficulty difficulty,
    ) => [
      for (final r in castRivals(
        Daily(kind, CalendarDate.parse(date), difficulty),
        names,
      ))
        (r.moves, r.timeMs, r.mistakes, r.hints),
    ];
    expect(of(lightsOutKind, '2026-12-01', Difficulty.hard), [
      (15, 46656, 0, 0),
      (13, 41547, 0, 0),
      (19, 47493, 0, 0),
      (13, 44132, 0, 0),
      (17, 47657, 0, 0),
      (15, 59044, 0, 0),
      (15, 53792, 0, 0),
      (17, 62941, 0, 0),
      (19, 67703, 0, 0),
      (17, 71863, 0, 0),
      (13, 64211, 0, 0),
      (17, 87943, 0, 0),
    ]);
    expect(of(sudokuKind, '2027-01-15', Difficulty.medium), [
      (59, 247375, 3, 0),
      (56, 288345, 0, 1),
      (56, 312448, 0, 0),
      (57, 418079, 1, 1),
      (57, 338087, 1, 0),
      (56, 416210, 0, 2),
      (57, 359411, 1, 0),
      (56, 412812, 0, 1),
      (58, 466079, 2, 1),
      (56, 464395, 0, 1),
      (56, 590781, 0, 0),
      (59, 541042, 3, 4),
    ]);
    expect(of(minesKind, '2027-02-28', Difficulty.easy), [
      (17, 44639, 0, 0),
      (17, 41424, 0, 0),
      (17, 61539, 0, 0),
      (17, 41989, 0, 0),
      (17, 64754, 0, 0),
      (17, 56641, 1, 0),
      (17, 81590, 1, 0),
      (17, 70143, 0, 0),
      (17, 64265, 0, 0),
      (17, 64328, 0, 1),
      (17, 79710, 0, 0),
      (17, 96975, 0, 0),
    ]);
    expect(of(takuzuKind, '2027-03-07', Difficulty.medium), [
      (51, 127467, 3, 0),
      (48, 133201, 0, 0),
      (48, 151700, 0, 2),
      (48, 178351, 0, 1),
      (50, 198671, 2, 0),
      (49, 214364, 1, 0),
      (48, 181802, 0, 0),
      (48, 172905, 0, 0),
      (49, 229298, 1, 1),
      (48, 266394, 0, 1),
      (48, 266902, 0, 0),
      (51, 289904, 3, 1),
    ]);
    expect(of(crownsKind, '2027-03-21', Difficulty.hard), [
      (8, 36966, 0, 0),
      (8, 43086, 0, 0),
      (8, 35363, 0, 0),
      (8, 44025, 0, 0),
      (9, 62038, 1, 0),
      (8, 56605, 0, 0),
      (8, 58320, 0, 0),
      (8, 64271, 0, 0),
      (8, 54631, 0, 0),
      (8, 64102, 0, 0),
      (8, 73577, 0, 0),
      (8, 103232, 0, 0),
    ]);
    expect(of(bridgesKind, '2027-04-04', Difficulty.easy), [
      (11, 29882, 0, 0),
      (11, 35664, 0, 0),
      (12, 35597, 1, 0),
      (11, 40227, 0, 0),
      (11, 40057, 0, 0),
      (11, 35861, 0, 0),
      (11, 45678, 0, 0),
      (11, 46437, 0, 0),
      (11, 48430, 0, 0),
      (11, 50511, 0, 0),
      (11, 63096, 0, 0),
      (12, 68159, 1, 0),
    ]);
  });

  test('speed and strong and weak kinds show in the times', () {
    for (final kind in kinds) {
      final ratios = List<double>.filled(12, 0);
      for (final (daily, results) in played[kind.id]!) {
        final base = entryFor(
          daily.date,
          daily.kind.registry,
        ).engine.simulateRival(daily.puzzle, '${daily.seed}|cast1|base', 2);
        for (var i = 0; i < 12; i++) {
          ratios[i] += results[i].timeMs / base.timeMs / 30;
        }
      }
      for (var i = 0; i < 12; i++) {
        final p = castProfiles[i];
        final expected = p.speedPct * (p.affinity[kind.id] ?? 100) / 10000;
        expect(
          ratios[i],
          closeTo(expected, expected * 0.04),
          reason: '${kind.id} rival $i',
        );
      }
    }
  });

  test('careless rivals slip more and dependent ones take more hints', () {
    final mistakes = List<int>.filled(12, 0);
    final hints = List<int>.filled(12, 0);
    for (final kind in kinds) {
      if (kind.ranking != Ranking.timeWithPenalties) continue;
      for (final (_, results) in played[kind.id]!) {
        for (var i = 0; i < 12; i++) {
          mistakes[i] += results[i].mistakes;
          hints[i] += results[i].hints;
        }
      }
    }
    // Profiles from most to least, each rate well apart from the next.
    for (final (counts, order) in [
      (mistakes, [11, 0, 6, 9, 3]),
      (hints, [11, 9, 2, 10, 3]),
    ]) {
      for (var i = 1; i < order.length; i++) {
        expect(counts[order[i - 1]], greaterThan(counts[order[i]]));
      }
    }
    expect(hints[6], 0);
  });

  test('Lights Out counts slips and hints as moves only', () {
    var careless = 0;
    var careful = 0;
    for (final (daily, results) in played['lightsout']!) {
      final optimum = (daily.puzzle! as LightsOutPuzzle).optimum;
      for (final r in results) {
        expect(r.moves - optimum, greaterThanOrEqualTo(0));
        expect((r.moves - optimum).isEven, isTrue);
        expect((r.mistakes, r.hints), (0, 0));
      }
      careless += results[11].moves - optimum;
      careful += results[3].moves - optimum;
    }
    expect(careless, greaterThan(careful));
  });

  test('a strong Lights Out rival outranks a weak one', () {
    int affinity(int i) => castProfiles[i].affinity['lightsout'] ?? 100;
    final strong = [
      for (var i = 0; i < 12; i++)
        if (affinity(i) < 100) i,
    ];
    final weak = [
      for (var i = 0; i < 12; i++)
        if (affinity(i) > 100) i,
    ];
    expect(strong, isNotEmpty);
    expect(weak, isNotEmpty);

    for (final difficulty in Difficulty.values) {
      // Summed over the days, so lower is better.
      final ranks = List<int>.filled(12, 0);
      for (var day = 0; day < 200; day++) {
        final daily = Daily(lightsOutKind, launchDate.addDays(day), difficulty);
        final results = castRivals(daily, names);
        for (var i = 0; i < 12; i++) {
          ranks[i] += results
              .where((r) => Ranking.movesThenTime.compare(r, results[i]) < 0)
              .length;
        }
      }
      for (final s in strong) {
        for (final w in weak) {
          expect(
            ranks[s],
            lessThan(ranks[w]),
            reason: '${difficulty.name}: rival $s against $w',
          );
        }
      }
    }
  });

  test('the median of the cast is about the middle V1 rival', () {
    for (final kind in kinds) {
      var cast = 0.0;
      var v1 = 0;
      for (final (daily, results) in played[kind.id]!) {
        final times = [for (final r in results) r.timeMs]..sort();
        cast += (times[5] + times[6]) / 2;
        v1 += daily.rivals()[2].timeMs;
      }
      expect(cast / v1, closeTo(1, 0.1), reason: kind.id);
    }
  });
}
