import 'package:dailygrid/core/lights_out.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/l10n/gen/app_localizations_en.dart';
import 'package:dailygrid/ui/puzzle_names.dart';
import 'package:dailygrid/ui/puzzles.dart';
import 'package:flutter_test/flutter_test.dart';

const _english = {
  'lightsout': ('Lights Out', 'Turn every light off.'),
  'sudoku': ('Sudoku', 'Fill every row, column and box with 1 to 9.'),
  'takuzu': ('Takuzu', 'Fill the grid with 0s and 1s.'),
  'crowns': ('Crowns', 'Place one crown in every row, column and region.'),
  'bridges': (
    'Bridges',
    'Join all the islands with the bridges their numbers ask.',
  ),
  'mines': ('Mines', 'Open every cell that has no mine.'),
};

void main() {
  test('every puzzle has its English name, goal and optimum line', () {
    final l10n = AppLocalizationsEn();
    for (final view in puzzleViews) {
      final kind = view.kind;
      expect((
        puzzleName(l10n, kind),
        puzzleGoal(l10n, kind),
      ), _english[kind.id]);
      final puzzle = kind.registry.first.engine.generate(
        'seed',
        Difficulty.easy,
      );
      expect(
        optimumLine(l10n, kind, puzzle),
        kind.id == 'lightsout'
            ? 'Fewest possible moves: ${(puzzle as LightsOutPuzzle).optimum}'
            : null,
      );
    }
  });
}
