import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/grid.dart';
import '../core/hint.dart';
import '../core/mines_kind.dart';
import '../core/mines_solver.dart';
import '../l10n/gen/app_localizations.dart';
import 'board_colors.dart';
import 'board_labels.dart';
import 'game_actions.dart';
import 'hint_panel.dart';

/// The Mines grid, the count of mines left and the action row, which an open
/// hint covers with its panel. A tap opens a cell; a short hold flags or
/// unflags it. Not a square grid with keys, so it does not use
/// `GridBoard`.
/// How long a finger rests on a cell to flag it.
const _holdToFlag = Duration(milliseconds: 300);

class MinesBoard extends StatefulWidget {
  const MinesBoard({
    super.key,
    required this.rules,
    required this.onMove,
    this.readOnly = false,
  });

  final MinesRules rules;
  final ValueChanged<GridMove> onMove;

  /// Only the grid, taking no input: no count or action row.
  final bool readOnly;

  @override
  State<MinesBoard> createState() => _MinesBoardState();
}

class _MinesBoardState extends State<MinesBoard> {
  void _move(GridMove move) {
    widget.onMove(move);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final puzzle = widget.rules.puzzle;
    final grid = AspectRatio(
      aspectRatio: puzzle.width / puzzle.height,
      child: Container(
        foregroundDecoration: BoxDecoration(
          border: Border.all(color: colors.onSurface, width: 2),
        ),
        child: Column(
          children: [
            for (var row = 0; row < puzzle.height; row++)
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var column = 0; column < puzzle.width; column++)
                      Expanded(child: _cell(row * puzzle.width + column)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
    if (widget.readOnly) return grid;
    final game = GameActions.maybeOf(context);
    final showHint = game?.onHint;
    final open = game?.openHint;
    final controls = Column(
      children: [
        Text(AppLocalizations.of(context).minesLeft(widget.rules.minesLeft)),
        const SizedBox(height: 8),
        ActionRow(
          children: [
            if (showHint != null)
              IconButton.outlined(
                tooltip: AppLocalizations.of(context).hintTooltip,
                icon: const Icon(Icons.lightbulb_outline),
                onPressed: showHint,
              ),
          ],
        ),
      ],
    );
    return Column(
      children: [
        grid,
        const SizedBox(height: 8),
        if (showHint == null)
          controls
        else
          // Room for the panel is always there, so nothing moves.
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 176),
            child: Stack(
              children: [
                Visibility(
                  visible: open == null,
                  maintainSize: true,
                  maintainState: true,
                  maintainAnimation: true,
                  child: controls,
                ),
                if (open != null)
                  Positioned.fill(
                    child: HintPanel(
                      hint: open,
                      onFill: game!.onFillHint!,
                      onClose: game.onCloseHint!,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _cell(int cell) {
    final colors = Theme.of(context).colorScheme;
    final width = widget.rules.puzzle.width;
    final value = widget.rules.view[cell];
    final hidden = value == minesHidden;
    final mine = value == minesMine;
    final flagged = widget.rules.isFlagged(cell);
    final hinted = widget.rules.isHinted(cell);
    final HintExplanation? hint = widget.readOnly
        ? null
        : GameActions.maybeOf(context)?.openHint;
    final target = hint?.cell == cell;
    final evidence = hint?.evidence.contains(cell) ?? false;
    final focus = hint?.focus.contains(cell) ?? false;
    final look = minesLook(
      colors,
      open: !hidden,
      mine: mine,
      hintTarget: target,
      hintFocus: focus,
      hintEvidence: evidence,
    );
    final line = BorderSide(color: minesLine(colors, open: !hidden));
    void flag() {
      HapticFeedback.mediumImpact();
      _move(GridMove.note(cell, 1));
    }

    final active = hidden && !hinted && !widget.readOnly;
    final tap = !active || flagged
        ? null
        : () => _move(GridMove.enter(cell, 1));
    final l10n = AppLocalizations.of(context);
    return Semantics(
      container: true,
      button: active,
      label: spokenList(l10n, [
        l10n.cellPosition(cell ~/ width + 1, cell % width + 1),
        if (flagged)
          l10n.mineFlagged
        else if (hidden)
          l10n.mineHidden
        else if (mine)
          l10n.mineMistake
        else if (value == 0)
          l10n.cellEmpty
        else
          l10n.minesAround(value),
        if (hinted) l10n.cellHintLocked,
        if (target)
          l10n.cellHintTarget
        else if (evidence)
          l10n.cellHintEvidence
        else if (focus)
          l10n.cellHintFocus,
      ]),
      onTap: tap,
      onLongPress: active ? flag : null,
      onLongPressHint: !active
          ? null
          : flagged
          ? l10n.mineUnflagHint
          : l10n.mineFlagHint,
      excludeSemantics: true,
      child: RawGestureDetector(
        key: ValueKey('cell-$cell'),
        behavior: HitTestBehavior.opaque,
        gestures: {
          if (tap != null)
            TapGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                  TapGestureRecognizer.new,
                  (recognizer) => recognizer.onTap = tap,
                ),
          if (active)
            LongPressGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<
                  LongPressGestureRecognizer
                >(
                  () => LongPressGestureRecognizer(duration: _holdToFlag),
                  (recognizer) => recognizer.onLongPress = flag,
                ),
        },
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: look.background,
            border: Border(right: line, bottom: line),
          ),
          child: Container(
            foregroundDecoration: look.outline == null
                ? null
                : BoxDecoration(
                    border: Border.all(
                      color: look.outline!,
                      width: look.outlineWidth,
                    ),
                  ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Padding(
                  padding: const EdgeInsets.all(6),
                  child: FittedBox(
                    child: flagged
                        ? Icon(Icons.flag, color: look.foreground)
                        : mine
                        ? Icon(Icons.brightness_7, color: look.foreground)
                        : Text(
                            value > 0 ? '$value' : ' ',
                            style: TextStyle(
                              color: look.foreground,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
                if (hinted)
                  Align(
                    alignment: Alignment.topRight,
                    child: Icon(Icons.lock, size: 8, color: look.foreground),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
