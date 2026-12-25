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
  List<String> howTo(AppLocalizations l10n) => [
    l10n.minesHowToBoard,
    l10n.minesHowToGoal,
    l10n.minesHowToTap,
    l10n.minesHowToMistake,
    l10n.minesHowToHint,
    l10n.minesHowToUndo,
  ];

  @override
  Widget example(BuildContext context) {
    final l10n = AppLocalizations.of(context);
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
      label: l10n.minesExampleLabel,
      excludeSemantics: true,
      child: Column(
        children: [
          Text(l10n.minesExampleQuestion, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [cell(true, ' '), cell(true, '1'), cell(false, ' ')],
          ),
          const SizedBox(height: 8),
          Text(l10n.minesExampleAnswer, textAlign: TextAlign.center),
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
