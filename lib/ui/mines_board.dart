import 'package:flutter/material.dart';

import '../core/grid.dart';
import '../core/mines_kind.dart';
import '../core/mines_solver.dart';
import 'board_colors.dart';
import 'game_actions.dart';

/// The Mines grid, the count of mines left and the action row. A tap opens a
/// cell, or flags it in flag mode; a long press always flags. Not a square
/// grid with keys, so it does not use `GridBoard`.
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
  bool _flagging = false;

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
    return Column(
      children: [
        grid,
        const SizedBox(height: 8),
        Text('Mines left: ${widget.rules.minesLeft}'),
        const SizedBox(height: 8),
        ActionRow(
          children: [
            IconButton.filledTonal(
              tooltip: 'Flag mode',
              isSelected: _flagging,
              icon: const Icon(Icons.flag_outlined),
              selectedIcon: const Icon(Icons.flag),
              onPressed: () => setState(() => _flagging = !_flagging),
            ),
          ],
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
    final look = minesLook(colors, open: !hidden, mine: mine);
    final line = BorderSide(color: minesLine(colors, open: !hidden));
    void flag() => _move(GridMove.note(cell, 1));
    final active = hidden && !widget.readOnly;
    final tap = !active
        ? null
        : _flagging
        ? flag
        : () => _move(GridMove.enter(cell, 1));
    return Semantics(
      container: true,
      button: active,
      label: [
        'Row ${cell ~/ width + 1}, column ${cell % width + 1}',
        if (flagged)
          'flagged'
        else if (hidden)
          'hidden'
        else if (mine)
          'mine, mistake'
        else if (value == 0)
          'empty'
        else
          '$value ${value == 1 ? 'mine' : 'mines'} around',
      ].join(', '),
      onTap: tap,
      onLongPress: active ? flag : null,
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('cell-$cell'),
        behavior: HitTestBehavior.opaque,
        onTap: tap,
        onLongPress: active ? flag : null,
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
        ),
      ),
    );
  }
}
