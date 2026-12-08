import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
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
}
