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
        '001000009000600018895700000900340005000009004700000300000002050040910000000004003',
        [
          ('Ada', 57, 199761, 0, 0),
          ('Bo', 57, 253624, 0, 0),
          ('Cleo', 59, 357915, 2, 0),
          ('Dex', 57, 416506, 0, 0),
          ('Echo', 58, 484288, 1, 0),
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
        '000697040009000802000050000005006000000240010003000098000000000038000400000019205',
        [
          ('Ada', 58, 218614, 0, 0),
          ('Bo', 58, 301032, 0, 0),
          ('Cleo', 59, 355425, 1, 0),
          ('Dex', 59, 397737, 1, 0),
          ('Echo', 58, 543456, 0, 0),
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
