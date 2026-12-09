import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/prng.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/core/sudoku.dart';
import 'package:dailygrid/core/sudoku_kind.dart';
import 'package:flutter_test/flutter_test.dart';

/// Published days. A failure here means a published puzzle or scoreboard
/// changed: fix the code, never these values.
void main() {
  test('registry and seed', () {
    expect(sudokuRegistry.first.effectiveFrom, launchDate);
    expect(sudokuRegistry.first.version, 1);
    expect(
      Daily(sudokuKind, launchDate, Difficulty.easy).seed,
      'dg1|sudoku|v1|2026-12-01|easy',
    );
  });

  test('grids and rival scoreboards', () {
    const pinned = [
      (
        '2026-12-01',
        Difficulty.easy,
        '001000009000600018895700246900340005000209074700186300360002050040910000207004003',
        [
          ('Ada', 45, 164027, 0, 0),
          ('Bo', 45, 214240, 0, 0),
          ('Cleo', 47, 260445, 2, 0),
          ('Dex', 45, 302562, 0, 0),
          ('Echo', 46, 387136, 1, 0),
        ],
      ),
      (
        '2026-12-01',
        Difficulty.medium,
        '810003000000800070032000091063050000000046002000010009080000040009000607400007080',
        [
          ('Ada', 56, 279396, 0, 0),
          ('Bo', 57, 332484, 1, 0),
          ('Cleo', 56, 433820, 0, 0),
          ('Dex', 56, 487550, 0, 0),
          ('Echo', 56, 547648, 0, 0),
        ],
      ),
      (
        '2026-12-01',
        Difficulty.hard,
        '050940038090080010010003900040008003700020001200000500000300007000000060000615009',
        [
          ('Ada', 55, 343794, 0, 0),
          ('Bo', 55, 388824, 0, 0),
          ('Cleo', 55, 476500, 0, 0),
          ('Dex', 56, 578400, 1, 0),
          ('Echo', 56, 850080, 1, 0),
        ],
      ),
      (
        '2026-12-08',
        Difficulty.easy,
        '080697040009000852000050900005906004000240010003070098000000730038725460000019285',
        [
          ('Ada', 45, 199176, 0, 0),
          ('Bo', 45, 203940, 0, 0),
          ('Cleo', 45, 293550, 0, 0),
          ('Dex', 45, 354062, 0, 0),
          ('Echo', 45, 403760, 0, 0),
        ],
      ),
      (
        '2026-12-08',
        Difficulty.medium,
        '050008030000700400300200010070102800004300007205470003028001000900000504000800000',
        [
          ('Ada', 54, 212420, 0, 0),
          ('Bo', 54, 258688, 0, 0),
          ('Cleo', 54, 299280, 0, 0),
          ('Dex', 54, 378400, 0, 0),
          ('Echo', 54, 517376, 0, 0),
        ],
      ),
      (
        '2026-12-08',
        Difficulty.hard,
        '100020030000600005350000800006090008001700000200030000000070260005000009020040103',
        [
          ('Ada', 58, 280520, 1, 0),
          ('Bo', 57, 390344, 0, 0),
          ('Cleo', 57, 479660, 0, 0),
          ('Dex', 58, 502800, 1, 0),
          ('Echo', 57, 542512, 0, 0),
        ],
      ),
    ];
    for (final (date, difficulty, givens, rivals) in pinned) {
      final daily = Daily(sudokuKind, CalendarDate.parse(date), difficulty);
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
  // seeds. Per difficulty the four of them pick all four bank entries.
  test('fallback grids, rivals and solver step order', () {
    const pinned = [
      (
        Difficulty.easy,
        'pin|0',
        '005041760000700000847209030009020000038190275750008010280475100100300407000000008',
        2921434084,
        2951759673,
      ),
      (
        Difficulty.easy,
        'pin|1',
        '000306507016920004907005006050009000000004620402000031001083450020070800084592070',
        568940927,
        3142829376,
      ),
      (
        Difficulty.easy,
        'pin|2',
        '403010800900070514150064009070003002500000000000027650380049205200030900090250103',
        4016497985,
        422761767,
      ),
      (
        Difficulty.easy,
        'pin|6',
        '500010020640020000100000405006105342020637890001209500000001000014850006263074000',
        2109250733,
        3421959431,
      ),
      (
        Difficulty.medium,
        'pin|0',
        '039500080000006050700003900002080000010000000597210008400000031070008690000070000',
        3002270252,
        3492215249,
      ),
      (
        Difficulty.medium,
        'pin|1',
        '068000000000400060000000900009108050047200008000000490486720500205000000000030020',
        4206788377,
        633304242,
      ),
      (
        Difficulty.medium,
        'pin|2',
        '001000000060010007270008000900000000015980040406003000104002006080460290000009170',
        2355452882,
        3808565808,
      ),
      (
        Difficulty.medium,
        'pin|6',
        '000050002200000900001000604006102403000306000080000700509860010018209000002000000',
        474467153,
        3968708093,
      ),
      (
        Difficulty.hard,
        'pin|0',
        '000000080002450000870010003000300042400000000090000700030700609050090070080000500',
        3359288793,
        3831448630,
      ),
      (
        Difficulty.hard,
        'pin|1',
        '100500020409000075000010000000200006710090040900708200200900500000000080083000007',
        2714612898,
        3523126246,
      ),
      (
        Difficulty.hard,
        'pin|2',
        '000000060380160050000540100000002000049000238003000400500000700060819000000000090',
        2354344881,
        2181922755,
      ),
      (
        Difficulty.hard,
        'pin|6',
        '090400078080000000007001040371200000000000000000007050060050700013000206000083000',
        2032238285,
        188082299,
      ),
    ];
    const engine = SudokuV1(maxAttempts: 0);
    final used = <SudokuTechnique>{};
    for (final (difficulty, seed, givens, rivals, steps) in pinned) {
      final puzzle = engine.generate(seed, difficulty);
      final reason = '$seed ${difficulty.name}';
      expect(puzzle.fromBank, isTrue, reason: reason);
      expect(puzzle.givens.join(), givens, reason: reason);
      final results = [
        for (var i = 0; i < SudokuV1.rivalCount; i++)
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
      final analysis = analyseSudoku(puzzle.givens);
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
    // No bank board needs an X-Wing; this published day does.
    final date = CalendarDate.parse('2026-12-08');
    final daily = Daily(sudokuKind, date, Difficulty.hard);
    final analysis = analyseSudoku(daily.puzzle.givens);
    used.addAll(analysis.steps.map((s) => s.technique));
    expect(
      fnv1a32(
        [
          for (final s in analysis.steps)
            '${s.technique.name},${s.cell},${s.value}',
        ].join(';'),
      ),
      2432347731,
    );
    expect(used, containsAll(SudokuTechnique.values));
  });
}
