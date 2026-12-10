import 'bridges_view.dart';
import 'crowns_view.dart';
import 'lights_out_view.dart';
import 'mines_view.dart';
import 'puzzle_view.dart';
import 'sudoku_view.dart';
import 'takuzu_view.dart';

/// Every puzzle in the app, in the order of the home screen.
const List<PuzzleView<Object?, Object?>> puzzleViews = [
  LightsOutView(),
  SudokuView(),
  TakuzuView(),
  CrownsView(),
  BridgesView(),
  MinesView(),
];
