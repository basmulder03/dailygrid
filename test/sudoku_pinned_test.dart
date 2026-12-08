import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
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
}
