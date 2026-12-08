import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/sudoku_kind.dart';
import 'package:dailygrid/ui/sudoku_view.dart';

import 'grid_widgets.dart';

void main() {
  gridWidgetTests(const SudokuView(), sudokuKind, difficulty: Difficulty.easy);
}
