import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/l10n/gen/app_localizations_en.dart';
import 'package:dailygrid/ui/puzzle_names.dart';
import 'package:dailygrid/ui/puzzles.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the English names, goals and optimum lines match the core', () {
    final l10n = AppLocalizationsEn();
    for (final view in puzzleViews) {
      final kind = view.kind;
      expect(puzzleName(l10n, kind), kind.title);
      expect(puzzleGoal(l10n, kind), kind.goal);
      final puzzle = kind.registry.first.engine.generate(
        'seed',
        Difficulty.easy,
      );
      expect(optimumLine(l10n, kind, puzzle), kind.optimumLine(puzzle));
    }
  });
}
