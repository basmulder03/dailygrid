import 'package:dailygrid/core/bridges.dart';
import 'package:dailygrid/core/bridges_kind.dart';
import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:flutter_test/flutter_test.dart';

/// Published days. A failure here means a published puzzle or scoreboard
/// changed: fix the code, never these values.
void main() {
  test('registry and seed', () {
    expect(bridgesRegistry.first.effectiveFrom, bridgesReleaseDate);
    expect(bridgesReleaseDate, launchDate);
    expect(bridgesRegistry.first.version, 1);
    expect(bridgesRegistry.first.engine, isA<BridgesV1>());
    expect(bridgesKind.id, 'bridges');
    expect(
      Daily(
        bridgesKind,
        const CalendarDate(2026, 12, 12),
        Difficulty.easy,
      ).seed,
      'dg1|bridges|v1|2026-12-12|easy',
    );
  });

  test('boards and rival scoreboards', () {
    const pinned = [
      (
        '2026-12-12',
        Difficulty.easy,
        '3..3.......2.1.1.2...4...7.3.......3.2.1.........',
        '2110211212120',
        [
          ('Ada', 15, 43182, 0, 0),
          ('Bo', 15, 47988, 0, 0),
          ('Cleo', 15, 61275, 0, 0),
          ('Dex', 15, 82237, 0, 0),
          ('Echo', 15, 102168, 0, 0),
        ],
      ),
      (
        '2026-12-12',
        Difficulty.medium,
        '.3......3..3.4.2.............3.....31...2.1...3.1.......1.2...3.2.......2..4....3',
        '21121200111011102101112',
        [
          ('Ada', 21, 56729, 0, 0),
          ('Bo', 21, 80626, 0, 0),
          ('Cleo', 21, 112212, 0, 0),
          ('Dex', 21, 122082, 0, 0),
          ('Echo', 21, 182864, 0, 0),
        ],
      ),
      (
        '2026-12-12',
        Difficulty.hard,
        '1.1..2..1..3..3.....3...........1..3..3............1...4.3..6.4............1......1....1..3...3...2.',
        '01100112112011110211221011',
        [
          ('Ada', 22, 56539, 0, 0),
          ('Bo', 22, 86355, 0, 0),
          ('Cleo', 22, 104800, 0, 0),
          ('Dex', 23, 138297, 1, 0),
          ('Echo', 23, 160006, 1, 0),
        ],
      ),
      (
        '2026-12-19',
        Difficulty.easy,
        '.......3.6.6.2.............1.......1.2........4.3',
        '2122220102',
        [
          ('Ada', 9, 27783, 0, 0),
          ('Bo', 9, 39456, 0, 0),
          ('Cleo', 9, 46032, 0, 0),
          ('Dex', 9, 50347, 0, 0),
          ('Echo', 9, 72336, 0, 0),
        ],
      ),
      (
        '2026-12-19',
        Difficulty.medium,
        '..3...3.2.................2...........5.6.4.1.............2.4.22.5..2....1....2..',
        '1211112122010021221',
        [
          ('Ada', 20, 55614, 0, 0),
          ('Bo', 21, 92707, 1, 0),
          ('Cleo', 20, 89240, 0, 0),
          ('Dex', 20, 120750, 0, 0),
          ('Echo', 21, 158043, 1, 0),
        ],
      ),
      (
        '2026-12-19',
        Difficulty.hard,
        '.2..2.1..1...........3...3...4......2.4....2.4.2...........2..2....3...2......4...........2.4.....3.',
        '1110011111222211201122',
        [
          ('Ada', 21, 66106, 0, 0),
          ('Bo', 22, 100505, 1, 0),
          ('Cleo', 21, 116900, 0, 0),
          ('Dex', 21, 125667, 0, 0),
          ('Echo', 21, 205744, 0, 0),
        ],
      ),
    ];
    for (final (date, difficulty, picture, solution, rivals) in pinned) {
      final daily = Daily(bridgesKind, CalendarDate.parse(date), difficulty);
      final reason = '$date ${difficulty.name}';
      expect(daily.puzzle.picture, picture, reason: reason);
      expect(daily.puzzle.solution.join(), solution, reason: reason);
      expect(daily.puzzle.rating, difficulty.index + 1, reason: reason);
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
