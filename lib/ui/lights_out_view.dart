import 'package:flutter/material.dart';

import '../core/lights_out.dart';
import '../core/lights_out_kind.dart';
import '../core/puzzle.dart';
import 'puzzle_view.dart';

class LightsOutView extends PuzzleView<LightsOutPuzzle, int> {
  const LightsOutView();

  @override
  PuzzleKind<LightsOutPuzzle, int> get kind => lightsOutKind;

  @override
  Widget board(PuzzleRules<int> rules, ValueChanged<int> onMove) {
    final lit = (rules as LightsOutRules).board;
    return GridView.count(
      crossAxisCount: lightsOutSize,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        for (var cell = 0; cell < lightsOutCells; cell++)
          _Light(
            cell: cell,
            on: lit & (1 << cell) != 0,
            onTap: () => onMove(cell),
          ),
      ],
    );
  }
}

class _Light extends StatelessWidget {
  const _Light({required this.cell, required this.on, required this.onTap});

  final int cell;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      container: true,
      button: true,
      label:
          'Row ${cell ~/ lightsOutSize + 1}, '
          'column ${cell % lightsOutSize + 1}, light ${on ? 'on' : 'off'}',
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: on ? colors.primary : colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          key: ValueKey('cell-$cell'),
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          // The icon tells on from off without relying on colour.
          child: Icon(
            on ? Icons.lightbulb : Icons.circle_outlined,
            color: on ? colors.onPrimary : colors.outline,
          ),
        ),
      ),
    );
  }
}
