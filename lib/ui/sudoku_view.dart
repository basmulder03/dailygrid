import 'package:flutter/material.dart';

import '../core/grid.dart';
import '../core/grid_rules.dart';
import '../core/puzzle.dart';
import '../core/sudoku.dart';
import '../core/sudoku_kind.dart';
import 'accents.dart';
import 'grid_board.dart';
import 'play_helper.dart';
import 'puzzle_view.dart';

class SudokuView extends PuzzleView<SudokuPuzzle, GridMove> {
  const SudokuView();

  static const _style = GridStyle(
    size: 9,
    symbols: ['1', '2', '3', '4', '5', '6', '7', '8', '9'],
    boxRows: 3,
    boxColumns: 3,
  );

  @override
  PuzzleKind<SudokuPuzzle, GridMove> get kind => sudokuKind;

  @override
  String get icon => 'sudoku';

  @override
  PuzzleAccent get accent => PuzzleAccent.sudoku;

  @override
  List<String> get howTo => const [
    'Sudoku is a grid of 9 by 9 cells, split into nine boxes of 3 by 3. Some '
        'cells are already filled.',
    'Goal: fill every cell so each row, column and box has the digits 1 to 9 '
        'exactly once. There is one solution, and you never need to guess.',
    'Tap a cell, then a digit. Turn on Notes to pencil in possibilities; '
        'notes are never mistakes.',
    'A mistake is a digit that repeats in its row, column or box. It is '
        'marked and counted once, only if it still repeats about 1 second '
        'later or when you move to another cell. A digit that only differs '
        'from the solution is neither marked nor counted.',
    'Hint explains the next cell logic can find; Fill it in then puts it '
        'there and locks the cell. A hint counts when it is shown.',
    'Undo takes back your last change. Restart clears your entries and keeps '
        'hinted cells. Neither lowers your time, mistakes or hints.',
  ];

  @override
  Widget example(BuildContext context) => Semantics(
    label:
        'Example: a row holding 1 to 8 and one empty cell. The empty cell '
        'must be 9.',
    excludeSemantics: true,
    child: const Column(
      children: [
        Text('Which digit is missing?', textAlign: TextAlign.center),
        SizedBox(height: 8),
        ExampleCells(['5', '3', '8', '1', '', '2', '7', '4', '6'], marked: 4),
        Icon(Icons.arrow_downward),
        ExampleCells(['5', '3', '8', '1', '9', '2', '7', '4', '6'], marked: 4),
        SizedBox(height: 8),
        Text('The row has no 9 yet.', textAlign: TextAlign.center),
      ],
    ),
  );

  static const _peers = PlayHelper(
    'peers',
    'Highlight row, column and box',
    'Shades the row, column and box of the selected cell.',
  );
  static const _sameDigit = PlayHelper(
    'sameDigit',
    'Highlight the same digit',
    'Outlines every cell holding the digit of the selected cell or of the '
        'number key you pressed, and marks that key.',
  );
  static const _fullKeys = PlayHelper(
    'fullKeys',
    'Disable a finished digit',
    'Turns off a number key once all nine of that digit are on the board.',
  );
  static const _clearNotes = PlayHelper(
    'clearNotes',
    'Clear notes of a placed digit',
    'Removes a digit from the notes in its row, column and box when you '
        'enter it.',
  );
  static const _conflicts = PlayHelper(
    'conflicts',
    'Mark duplicates',
    'Marks entries that repeat a digit in a row, column or box at once. The '
        'marking does not check against the solution.',
  );

  @override
  bool get hostsGameActions => true;

  @override
  List<PlayHelper> get helpers => const [
    _peers,
    _sameDigit,
    _fullKeys,
    _clearNotes,
    _conflicts,
  ];

  @override
  Widget board(
    PuzzleRules<GridMove> rules,
    ValueChanged<GridMove> onMove,
    bool Function(PlayHelper helper) isOn,
  ) => GridBoard(
    rules: rules as GridRules,
    style: _style,
    onMove: onMove,
    helpers: GridHelpers(
      peers: isOn(_peers),
      sameDigit: isOn(_sameDigit),
      fullKeys: isOn(_fullKeys),
      clearNotes: isOn(_clearNotes),
      conflicts: isOn(_conflicts),
    ),
  );

  @override
  Widget readOnlyBoard(PuzzleRules<GridMove> rules) => GridBoard(
    rules: rules as GridRules,
    style: _style,
    onMove: (_) {},
    readOnly: true,
  );
}
