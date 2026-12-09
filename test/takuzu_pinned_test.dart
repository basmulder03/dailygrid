import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/prng.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/core/takuzu.dart';
import 'package:dailygrid/core/takuzu_kind.dart';
import 'package:flutter_test/flutter_test.dart';

/// Published days. A failure here means a published puzzle or scoreboard
/// changed: fix the code, never these values.
void main() {
  test('registry and seed', () {
    expect(takuzuRegistry.first.effectiveFrom, launchDate);
    expect(takuzuRegistry.first.version, 1);
    expect(
      Daily(takuzuKind, launchDate, Difficulty.easy).seed,
      'dg1|takuzu|v1|2026-12-01|easy',
    );
  });

  test('grids and rival scoreboards', () {
    const pinned = [
      (
        '2026-12-01',
        Difficulty.easy,
        '101002020100100022010002200010210001',
        [
          ('Ada', 21, 47989, 0, 0),
          ('Bo', 21, 56856, 0, 0),
          ('Cleo', 21, 77280, 0, 0),
          ('Dex', 21, 87112, 0, 0),
          ('Echo', 22, 99072, 1, 0),
        ],
      ),
      (
        '2026-12-01',
        Difficulty.medium,
        '1000020002200202000010001100000000000200000101020020002000000000',
        [
          ('Ada', 49, 126074, 0, 0),
          ('Bo', 49, 167104, 0, 0),
          ('Cleo', 49, 205150, 0, 0),
          ('Dex', 50, 227400, 1, 0),
          ('Echo', 49, 292432, 0, 0),
        ],
      ),
      (
        '2026-12-01',
        Difficulty.hard,
        '0000220022010000100000011000010000000000011000002000102001000000000000000000200000000000001010000102',
        [
          ('Ada', 80, 214656, 0, 0),
          ('Bo', 80, 261440, 0, 0),
          ('Cleo', 80, 354320, 0, 0),
          ('Dex', 81, 438087, 1, 0),
          ('Echo', 83, 608616, 3, 1),
        ],
      ),
      (
        '2026-12-08',
        Difficulty.easy,
        '020001120201001000000010010000200110',
        [
          ('Ada', 24, 47024, 0, 0),
          ('Bo', 24, 57240, 0, 0),
          ('Cleo', 24, 80295, 0, 0),
          ('Dex', 24, 107325, 0, 0),
          ('Echo', 25, 130680, 1, 0),
        ],
      ),
      (
        '2026-12-08',
        Difficulty.medium,
        '0001000000000020000210000000200010000001100100100200020000011000',
        [
          ('Ada', 50, 122304, 0, 0),
          ('Bo', 50, 150528, 0, 0),
          ('Cleo', 51, 214225, 1, 1),
          ('Dex', 51, 272643, 1, 0),
          ('Echo', 50, 288768, 0, 0),
        ],
      ),
      (
        '2026-12-08',
        Difficulty.hard,
        '0010002000220000200000000001000101000010000001020000000100000002000100001000000001100001002000000101',
        [
          ('Ada', 79, 224152, 0, 0),
          ('Bo', 79, 241032, 0, 0),
          ('Cleo', 79, 301290, 0, 0),
          ('Dex', 79, 494587, 0, 0),
          ('Echo', 79, 595340, 0, 1),
        ],
      ),
    ];
    for (final (date, difficulty, givens, rivals) in pinned) {
      final daily = Daily(takuzuKind, CalendarDate.parse(date), difficulty);
      final reason = '$date ${difficulty.name}';
      expect(daily.puzzle.givens.join(), givens, reason: reason);
      expect(
        [
          for (final r in daily.rivals())
            (r.name, r.moves, r.timeMs, r.mistakes, r.hints),
        ],
        rivals,
        reason: reason,
      );
    }
  });

  // No date from 2026-12-01 to early 2031 falls back, so these use made-up
  // seeds. Per difficulty they pick all four bank entries, and each of the four
  // transform flags is both on and off and differs from every other somewhere.
  test('fallback grids, rivals and solver step order', () {
    const pinned = [
      (
        Difficulty.easy,
        'pin|0',
        '200100002001010001001000020010120200',
        566093153,
        2386107666,
      ),
      (
        Difficulty.easy,
        'pin|1',
        '202011200001010200020000100022101022',
        724945085,
        637126736,
      ),
      (
        Difficulty.easy,
        'pin|2',
        '020010100200000200001002011002200020',
        2335088547,
        1657304572,
      ),
      (
        Difficulty.easy,
        'pin|3',
        '220101200001001020000010110002110202',
        2087418372,
        1650914295,
      ),
      (
        Difficulty.easy,
        'pin|6',
        '020010100002020110000000001010200001',
        1347529362,
        3914836412,
      ),
      (
        Difficulty.medium,
        'pin|0',
        '0010000002000011000000010011000020100000010001000000002120001020',
        1681061898,
        1824821347,
      ),
      (
        Difficulty.medium,
        'pin|1',
        '0000100000101001020002000000000002000020000000000220202002002001',
        3742652068,
        693579972,
      ),
      (
        Difficulty.medium,
        'pin|2',
        '1010000000100000200000020100010020001100000000000000100100120200',
        2182347950,
        46499633,
      ),
      (
        Difficulty.medium,
        'pin|3',
        '0002000020020200001000100000000001000010000000000101011020010010',
        3004129177,
        3442291697,
      ),
      (
        Difficulty.medium,
        'pin|6',
        '2010000001000020000200002002002000000100011000200000000120020201',
        2635321387,
        1609283292,
      ),
      (
        Difficulty.hard,
        'pin|0',
        '0100000010220020020000000010000000200000022000101020010000000000202200020000100100000200001001021001',
        3632327893,
        867109765,
      ),
      (
        Difficulty.hard,
        'pin|1',
        '1000200100000020001000100100000200000102020200000010001000002002000002000000110000001022002000010000',
        1217975743,
        3086744287,
      ),
      (
        Difficulty.hard,
        'pin|2',
        '0000100220000010002000020000000000000000010000000201020120020010010010000200000000001000200100000001',
        855200287,
        489868309,
      ),
      (
        Difficulty.hard,
        'pin|3',
        '0020010002020001000000002002001020000010000000101000000200021000001001002200000000110200000000200001',
        3363518262,
        2972847931,
      ),
      (
        Difficulty.hard,
        'pin|6',
        '0000220000022000000001002000202000200001000100000010000001010000200100000020000200000020000000000020',
        466890454,
        1750380092,
      ),
    ];
    const engine = TakuzuV1(maxAttempts: 0);
    final used = <TakuzuTechnique>{};
    for (final (difficulty, seed, givens, rivals, steps) in pinned) {
      final puzzle = engine.generate(seed, difficulty);
      final reason = '$seed ${difficulty.name}';
      expect(puzzle.fromBank, isTrue, reason: reason);
      expect(puzzle.givens.join(), givens, reason: reason);
      final results = [
        for (var i = 0; i < TakuzuV1.rivalCount; i++)
          engine.simulateRival(puzzle, '$seed|rival|$i', i),
      ];
      expect(
        fnv1a32(
          [
            for (final r in results)
              '${r.name},${r.moves},${r.timeMs},${r.mistakes},${r.hints}',
          ].join(';'),
        ),
        rivals,
        reason: reason,
      );
      // Hints follow this order, so it is pinned too.
      final analysis = analyseTakuzu(puzzle.givens);
      used.addAll(analysis.steps.map((s) => s.technique));
      expect(
        fnv1a32(
          [
            for (final s in analysis.steps)
              '${s.technique.name},${s.cell},${s.value}',
          ].join(';'),
        ),
        steps,
        reason: reason,
      );
    }
    expect(used, containsAll(TakuzuTechnique.values));
  });
}
