import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/mines.dart';
import 'package:dailygrid/core/mines_kind.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fixed seeds. A failure here means the generator or its rivals changed.
void main() {
  test('registry and seed', () {
    expect(minesRegistry.first.effectiveFrom, minesReleaseDate);
    expect(minesReleaseDate, launchDate);
    expect(minesRegistry.first.version, 1);
    expect(minesRegistry.first.engine, isA<MinesV1>());
    expect(minesKind.id, 'mines');
    expect(
      Daily(minesKind, const CalendarDate(2026, 12, 10), Difficulty.easy).seed,
      'dg1|mines|v1|2026-12-10|easy',
    );
  });

  test('boards and rival scoreboards', () {
    const pinned = [
      (
        Difficulty.easy,
        36,
        '1010000000000000001001010010000100000000000000000000000010000101',
        [
          ('Ada', 10, 28828, 0, 0),
          ('Bo', 10, 39065, 0, 0),
          ('Cleo', 10, 47000, 1, 0),
          ('Dex', 10, 54880, 0, 0),
          ('Echo', 10, 84582, 0, 0),
        ],
      ),
      (
        Difficulty.medium,
        19,
        '00100000000000011000001000000000110001000001101000000000100001010000000000011000',
        [
          ('Ada', 29, 81084, 0, 0),
          ('Bo', 29, 92948, 0, 0),
          ('Cleo', 29, 138199, 0, 0),
          ('Dex', 29, 143702, 0, 0),
          ('Echo', 29, 178068, 0, 0),
        ],
      ),
      (
        Difficulty.hard,
        21,
        '000000001000001000000000101000000011000010000001000000000001000000100001101000000011110001000000110',
        [
          ('Ada', 41, 100690, 0, 0),
          ('Bo', 41, 134148, 0, 0),
          ('Cleo', 41, 167685, 0, 0),
          ('Dex', 41, 175670, 0, 0),
          ('Echo', 41, 252964, 0, 0),
        ],
      ),
    ];
    const engine = MinesV1();
    for (final (difficulty, start, mines, rivals) in pinned) {
      final seed = 'pinned|${difficulty.name}';
      final puzzle = engine.generate(seed, difficulty);
      expect(puzzle.fromBank, isFalse, reason: seed);
      expect(puzzle.start, start, reason: seed);
      expect(puzzle.mines.join(), mines, reason: seed);
      expect(
        [
          for (var i = 0; i < MinesV1.rivalCount; i++)
            engine.simulateRival(puzzle, '$seed|rival|$i', i),
        ].map((r) => (r.name, r.moves, r.timeMs, r.mistakes, r.hints)),
        rivals,
        reason: seed,
      );
    }
  });
}
