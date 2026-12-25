import 'dart:math';

import 'package:flutter/material.dart';

import '../core/grid.dart';
import '../core/grid_rules.dart';
import '../core/puzzle.dart';
import '../core/takuzu.dart';
import '../core/takuzu_kind.dart';
import 'accents.dart';
import 'grid_board.dart';
import 'play_helper.dart';
import 'puzzle_view.dart';

class TakuzuView extends PuzzleView<TakuzuPuzzle, GridMove> {
  const TakuzuView();

  @override
  PuzzleKind<TakuzuPuzzle, GridMove> get kind => takuzuKind;

  @override
  String get icon => 'takuzu';

  @override
  PuzzleAccent get accent => PuzzleAccent.takuzu;

  @override
  List<String> get howTo => const [
    'Takuzu is a square grid of 0s and 1s. Some cells are already filled. '
        'Easy is 6 by 6, medium 8 by 8, hard 10 by 10.',
    'Goal: fill every cell so that no row or column has three equal symbols '
        'next to each other, each has as many 0s as 1s, and no two rows are '
        'the same, nor two columns. There is one solution.',
    'Tap a cell to change it: empty, 0, 1 and empty again. The 0, 1 and '
        'erase keys work too. Given and hinted cells do not change.',
    'A mistake is an entry that breaks a rule: three in a row, too many 0s '
        'or 1s in a row or column, or two identical full rows or columns. It '
        'is marked and counted once, only if the break is still there about '
        '1 second later or when you move to another cell. A symbol that only '
        'differs from the solution is neither marked nor counted.',
    'Hint explains the next cell logic can find; Fill it in then puts it '
        'there and locks the cell. A hint counts when it is shown.',
    'Undo takes back your last change. Restart clears your entries and keeps '
        'hinted cells. Neither lowers your time, mistakes or hints.',
  ];

  @override
  Widget example(BuildContext context) => Semantics(
    label:
        'Example: after two 0s side by side, the next cell must be 1, '
        'because three equal symbols in a row are not allowed.',
    excludeSemantics: true,
    child: const Column(
      children: [
        Text('What comes after two 0s?', textAlign: TextAlign.center),
        SizedBox(height: 8),
        ExampleCells(['1', '0', '0', '', '', ''], marked: 3),
        Icon(Icons.arrow_downward),
        ExampleCells(['1', '0', '0', '1', '', ''], marked: 3),
        SizedBox(height: 8),
        Text('A third 0 is not allowed.', textAlign: TextAlign.center),
      ],
    ),
  );

  static const _peers = PlayHelper(
    'peers',
    'Highlight row and column',
    'Shades the row and column of the selected cell.',
  );
  static const _counts = PlayHelper(
    'counts',
    'Show remaining 0s and 1s',
    'Under the board: how many 0s and 1s the selected row and column still '
        'need.',
  );
  static const _complete = PlayHelper(
    'complete',
    'Mark completed rows and columns',
    'Softly greys a row or column that is full and breaks no rule.',
  );
  static const _triples = PlayHelper(
    'triples',
    'Mark three in a row',
    'Marks three equal symbols next to each other at once. The marking does '
        'not check against the solution.',
  );

  @override
  bool get hostsGameActions => true;

  @override
  List<PlayHelper> get helpers => const [_peers, _counts, _complete, _triples];

  @override
  Widget board(
    PuzzleRules<GridMove> rules,
    ValueChanged<GridMove> onMove,
    bool Function(PlayHelper helper) isOn,
  ) {
    final grid = rules as GridRules;
    return GridBoard(
      rules: grid,
      style: _style(grid),
      onMove: onMove,
      tapCycles: true,
      helpers: GridHelpers(
        peers: isOn(_peers),
        counts: isOn(_counts),
        complete: isOn(_complete),
        triples: isOn(_triples),
      ),
    );
  }

  GridStyle _style(GridRules grid) {
    final size = sqrt(grid.givens.length).round();
    return GridStyle(
      size: size,
      symbols: const ['0', '1'],
      boxRows: size,
      boxColumns: size,
      keysPerRow: 3,
      reserveCounts: true,
    );
  }

  @override
  Widget readOnlyBoard(PuzzleRules<GridMove> rules) => GridBoard(
    rules: rules as GridRules,
    style: _style(rules),
    onMove: (_) {},
    readOnly: true,
  );
}
