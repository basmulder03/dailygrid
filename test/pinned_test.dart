import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:flutter_test/flutter_test.dart';

/// Published days. A failure here means a published puzzle or scoreboard
/// changed: fix the code, never these values.
void main() {
  test('boards and optima', () {
    const pinned = [
      ('2026-12-01', Difficulty.easy, 0x15b8788, 4),
      ('2026-12-01', Difficulty.medium, 0x149e5ad, 8),
      ('2026-12-01', Difficulty.hard, 0x16566d4, 13),
      ('2026-12-08', Difficulty.easy, 0x10950c4, 5),
      ('2026-12-08', Difficulty.medium, 0x0493c6b, 8),
      ('2026-12-08', Difficulty.hard, 0x05f7262, 13),
    ];
    for (final (date, difficulty, board, optimum) in pinned) {
      final puzzle = DailyPuzzle(CalendarDate.parse(date), difficulty).puzzle;
      final reason = '$date ${difficulty.name}';
      expect(puzzle.board, board, reason: reason);
      expect(puzzle.optimum, optimum, reason: reason);
    }
  });

  test('rival scoreboard', () {
    final rivals = DailyPuzzle(launchDate, Difficulty.medium).rivals();
    expect(
      [for (final r in rivals) (r.name, r.moves, r.timeMs)],
      [
        ('Ada', 8, 19063),
        ('Bo', 8, 19683),
        ('Cleo', 8, 22111),
        ('Dex', 8, 39502),
        ('Echo', 8, 47948),
      ],
    );
  });
}
