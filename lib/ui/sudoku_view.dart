import 'package:flutter/material.dart';

import '../core/grid.dart';
import '../core/grid_rules.dart';
import '../core/puzzle.dart';
import '../core/sudoku.dart';
import '../core/sudoku_kind.dart';
import '../l10n/gen/app_localizations.dart';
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
  List<String> howTo(AppLocalizations l10n) => [
    l10n.sudokuHowToBoard,
    l10n.sudokuHowToGoal,
    l10n.sudokuHowToTap,
    l10n.sudokuHowToMistake,
    l10n.gridHowToHint,
    l10n.gridHowToUndo,
  ];

  @override
  Widget example(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      label: l10n.sudokuExampleLabel,
      excludeSemantics: true,
      child: Column(
        children: [
          Text(l10n.sudokuExampleQuestion, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          const ExampleCells([
            '5',
            '3',
            '8',
            '1',
            '',
            '2',
            '7',
            '4',
            '6',
          ], marked: 4),
          const Icon(Icons.arrow_downward),
          const ExampleCells([
            '5',
            '3',
            '8',
            '1',
            '9',
            '2',
            '7',
            '4',
            '6',
          ], marked: 4),
          const SizedBox(height: 8),
          Text(l10n.sudokuExampleAnswer, textAlign: TextAlign.center),
        ],
      ),
    );
  }

  static final _peers = PlayHelper(
    'peers',
    (l10n) => l10n.sudokuPeersTitle,
    (l10n) => l10n.sudokuPeersDescription,
  );
  static final _sameDigit = PlayHelper(
    'sameDigit',
    (l10n) => l10n.sudokuSameDigitTitle,
    (l10n) => l10n.sudokuSameDigitDescription,
  );
  static final _fullKeys = PlayHelper(
    'fullKeys',
    (l10n) => l10n.sudokuFullKeysTitle,
    (l10n) => l10n.sudokuFullKeysDescription,
  );
  static final _clearNotes = PlayHelper(
    'clearNotes',
    (l10n) => l10n.sudokuClearNotesTitle,
    (l10n) => l10n.sudokuClearNotesDescription,
  );
  static final _conflicts = PlayHelper(
    'conflicts',
    (l10n) => l10n.sudokuConflictsTitle,
    (l10n) => l10n.sudokuConflictsDescription,
  );

  @override
  bool get hostsGameActions => true;

  @override
  List<PlayHelper> get helpers => [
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
