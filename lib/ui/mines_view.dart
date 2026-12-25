import 'package:flutter/material.dart';

import '../core/grid.dart';
import '../core/mines.dart';
import '../core/mines_kind.dart';
import '../core/puzzle.dart';
import '../l10n/gen/app_localizations.dart';
import 'accents.dart';
import 'board_colors.dart';
import 'mines_board.dart';
import 'play_helper.dart';
import 'puzzle_view.dart';

class MinesView extends PuzzleView<MinesPuzzle, GridMove> {
  const MinesView();

  @override
  PuzzleKind<MinesPuzzle, GridMove> get kind => minesKind;

  @override
  String get icon => 'mines';

  @override
  PuzzleAccent get accent => PuzzleAccent.mines;

  @override
  List<String> howTo(AppLocalizations l10n) => const [
    'Mines is a grid of covered cells, some of which hide a mine. Easy is 8 '
        'by 8 with 10 mines, medium 8 by 10 with 15, hard 9 by 11 with 20.',
    'Goal: open every cell that has no mine. A number says how many mines '
        'are in the cells around it, corners included. Some cells are open '
        'from the start, and from there you never need to guess.',
    'Tap a cell to open it. Long press to flag a cell you think is a mine, '
        'or turn on Flag mode and tap. A flagged cell cannot be opened until '
        'you remove the flag.',
    'Opening a mine counts as one mistake, and the game goes on.',
    'Hint explains a cell that logic can decide, or points at a wrong flag. '
        'Fill it in then opens the cell, or flags it if it is a mine, and '
        'locks it. A hint counts when it is shown. The scoreboard adds 60 s '
        'to your time for each hint and 20 s for each mistake.',
    'Undo only takes back flags you placed: an opened cell stays open. '
        'Restart covers your cells again and removes your flags, but keeps '
        'hinted cells. Neither lowers your time, mistakes or hints.',
  ];

  @override
  Widget example(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    const side = 30.0;
    Widget cell(bool open, String text) {
      final look = minesLook(colors, open: open);
      return Container(
        width: side,
        height: side,
        decoration: BoxDecoration(
          color: look.background,
          border: Border.all(color: minesLine(colors, open: open)),
        ),
        padding: const EdgeInsets.all(5),
        child: FittedBox(
          child: Text(
            text,
            style: TextStyle(
              color: look.foreground,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      );
    }

    return Semantics(
      label:
          'Example: an open cell numbered 1 with one covered cell next to it. '
          'That cell is the mine.',
      excludeSemantics: true,
      child: Column(
        children: [
          const Text('Where is the mine?', textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [cell(true, ' '), cell(true, '1'), cell(false, ' ')],
          ),
          const SizedBox(height: 8),
          const Text(
            'The 1 touches only one covered cell, so the mine is there.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  @override
  bool get hostsGameActions => true;

  @override
  Widget board(
    PuzzleRules<GridMove> rules,
    ValueChanged<GridMove> onMove,
    bool Function(PlayHelper helper) isOn,
  ) => MinesBoard(rules: rules as MinesRules, onMove: onMove);

  @override
  Widget readOnlyBoard(PuzzleRules<GridMove> rules) =>
      MinesBoard(rules: rules as MinesRules, onMove: (_) {}, readOnly: true);
}
