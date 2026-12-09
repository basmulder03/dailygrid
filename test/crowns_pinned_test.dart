import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/crowns.dart';
import 'package:dailygrid/core/crowns_kind.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:flutter_test/flutter_test.dart';

/// Published days. A failure here means a published puzzle or scoreboard
/// changed: fix the code, never these values.
void main() {
  test('registry and seed', () {
    expect(crownsRegistry.first.effectiveFrom, crownsReleaseDate);
    expect(crownsReleaseDate, const CalendarDate(2026, 12, 10));
    expect(crownsRegistry.first.version, 1);
    expect(crownsRegistry.first.engine, isA<CrownsV1>());
    expect(crownsKind.id, 'crowns');
    expect(
      Daily(crownsKind, crownsReleaseDate, Difficulty.easy).seed,
      'dg1|crowns|v1|2026-12-10|easy',
    );
  });

  test('boards and rival scoreboards', () {
    const pinned = [
      (
        '2026-12-10',
        Difficulty.easy,
        '511112111222444423444403440003440000',
        '100000001000000010010000000001000100',
        [
          ('Ada', 6, 17576, 0, 0),
          ('Bo', 6, 22048, 0, 0),
          ('Cleo', 6, 22880, 0, 0),
          ('Dex', 7, 41668, 1, 0),
          ('Echo', 6, 38272, 0, 0),
        ],
      ),
      (
        '2026-12-10',
        Difficulty.medium,
        '5550002555022255522225511123566122646611666666666',
        '0000010010000000001000000001000100010000000010000',
        [
          ('Ada', 7, 18882, 0, 1),
          ('Bo', 7, 32648, 0, 0),
          ('Cleo', 7, 38500, 0, 0),
          ('Dex', 7, 48606, 0, 0),
          ('Echo', 8, 67200, 1, 0),
        ],
      ),
      (
        '2026-12-10',
        Difficulty.hard,
        '1114445516664550166655501660555033705200337055003770550033300000',
        '0000100000000010000100001000000000000100001000000000000101000000',
        [
          ('Ada', 8, 29016, 0, 0),
          ('Bo', 8, 34968, 0, 0),
          ('Cleo', 9, 47000, 1, 0),
          ('Dex', 8, 66262, 0, 0),
          ('Echo', 8, 71424, 0, 0),
        ],
      ),
      (
        '2026-12-17',
        Difficulty.easy,
        '022555222525222225111243111133111133',
        '100000000100010000000010001000000001',
        [
          ('Ada', 6, 17745, 0, 0),
          ('Bo', 6, 22464, 0, 0),
          ('Cleo', 6, 24700, 0, 0),
          ('Dex', 6, 33800, 0, 0),
          ('Echo', 6, 35360, 0, 0),
        ],
      ),
      (
        '2026-12-17',
        Difficulty.medium,
        '1111112331612266661156666655600644566004550004445',
        '0000001010000000001001000000001000000000100001000',
        [
          ('Ada', 7, 26832, 0, 0),
          ('Bo', 7, 32680, 0, 0),
          ('Cleo', 7, 43000, 0, 0),
          ('Dex', 8, 61031, 1, 0),
          ('Echo', 7, 57792, 0, 0),
        ],
      ),
      (
        '2026-12-17',
        Difficulty.hard,
        '7770554473705554737005553330555633305666330056260002222600011222',
        '1000000000000001010000000000100000000010001000000000010000010000',
        [
          ('Ada', 8, 35470, 0, 0),
          ('Bo', 8, 36720, 0, 0),
          ('Cleo', 8, 46410, 0, 0),
          ('Dex', 8, 59925, 0, 0),
          ('Echo', 8, 70992, 0, 0),
        ],
      ),
    ];
    for (final (date, difficulty, regions, solution, rivals) in pinned) {
      final daily = Daily(crownsKind, CalendarDate.parse(date), difficulty);
      final reason = '$date ${difficulty.name}';
      expect(daily.puzzle.regions.join(), regions, reason: reason);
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
