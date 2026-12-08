import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/sudoku_kind.dart';
import 'package:dailygrid/core/takuzu_kind.dart';
import 'package:dailygrid/ui/takuzu_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'grid_widgets.dart';
import 'pump.dart';

void main() {
  testWidgets('home lists all three puzzles and generates none', (
    tester,
  ) async {
    final model = await pumpPhone(tester);
    for (final title in ['Lights Out', 'Sudoku', 'Takuzu']) {
      await tester.scrollUntilVisible(
        find.text(title),
        200,
        scrollable: find.descendant(
          of: find.byKey(const ValueKey('home-list')),
          matching: find.byType(Scrollable),
        ),
      );
    }
    for (final difficulty in Difficulty.values) {
      for (final kind in <PuzzleKind<Object?, Object?>>[
        sudokuKind,
        takuzuKind,
      ]) {
        expect(model.dailies.ready(kind, model.today, difficulty), isNull);
      }
    }
  });

  gridWidgetTests(const TakuzuView(), takuzuKind, difficulty: Difficulty.easy);
}
