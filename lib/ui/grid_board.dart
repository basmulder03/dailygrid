import 'package:flutter/material.dart';

import '../core/grid.dart';
import '../core/grid_rules.dart';

/// How the grid of one puzzle looks.
class GridStyle {
  const GridStyle({
    required this.size,
    required this.symbols,
    required this.boxRows,
    required this.boxColumns,
    this.keysPerRow = 5,
  });

  /// Cells along each side.
  final int size;

  /// The text of the values 1, 2 and so on.
  final List<String> symbols;

  /// Heavier lines every so many rows and columns.
  final int boxRows;
  final int boxColumns;
  final int keysPerRow;
}

/// A grid, the keys that fill its selected cell, and the hint button. Tapping a
/// cell only selects it, so nothing counts until a key is chosen.
class GridBoard extends StatefulWidget {
  const GridBoard({
    super.key,
    required this.rules,
    required this.style,
    required this.onMove,
  });

  final GridRules rules;
  final GridStyle style;
  final ValueChanged<GridMove> onMove;

  @override
  State<GridBoard> createState() => _GridBoardState();
}

class _GridBoardState extends State<GridBoard> {
  int? _selected;
  bool _noting = false;

  GridRules get rules => widget.rules;
  GridStyle get style => widget.style;

  void _enter(int value) {
    final cell = _selected;
    if (cell == null) return;
    widget.onMove(
      _noting && value != 0
          ? GridMove.note(cell, value)
          : GridMove.enter(cell, value),
    );
    setState(() {});
  }

  void _hint() {
    widget.onMove(const GridMove.hint());
    setState(() => _selected = rules.lastHint?.cell ?? _selected);
  }

  String _place(int cell) =>
      'row ${cell ~/ style.size + 1}, column ${cell % style.size + 1}';

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final selected = _selected;
    final editable = selected != null && !rules.isLocked(selected);
    final hint = rules.lastHint;
    return Column(
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: Container(
            foregroundDecoration: BoxDecoration(
              border: Border.all(color: colors.onSurface, width: 2),
            ),
            child: Column(
              children: [
                for (var row = 0; row < style.size; row++)
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var column = 0; column < style.size; column++)
                          Expanded(child: _cell(row * style.size + column)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (hint != null)
          Text(
            '${hint.technique}: ${style.symbols[hint.value - 1]} in '
            '${_place(hint.cell)}.',
            textAlign: TextAlign.center,
          ),
        const SizedBox(height: 4),
        ..._keys(editable),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            if (rules.notesAllowed)
              FilterChip(
                label: const Text('Notes'),
                selected: _noting,
                onSelected: (on) => setState(() => _noting = on),
              ),
            OutlinedButton.icon(
              icon: const Icon(Icons.lightbulb_outline),
              label: const Text('Hint'),
              onPressed: _hint,
            ),
          ],
        ),
      ],
    );
  }

  Widget _cell(int cell) {
    final colors = Theme.of(context).colorScheme;
    final value = rules.cells[cell];
    final notes = rules.notes[cell];
    final given = rules.isGiven(cell);
    final hinted = rules.isHinted(cell);
    final wrong = rules.isWrong(cell);
    final selected = cell == _selected;
    final background = selected
        ? colors.primaryContainer
        : wrong
        ? colors.errorContainer
        : hinted
        ? colors.tertiaryContainer
        : given
        ? colors.surfaceContainerHighest
        : colors.surface;
    final foreground = selected
        // A mistake stays red under the selection.
        ? (wrong ? colors.error : colors.onPrimaryContainer)
        : wrong
        ? colors.onErrorContainer
        : hinted
        ? colors.onTertiaryContainer
        : given
        ? colors.onSurface
        : colors.primary;
    final row = cell ~/ style.size;
    final column = cell % style.size;
    BorderSide line(bool heavy) => BorderSide(
      color: heavy ? colors.onSurface : colors.outlineVariant,
      width: heavy ? 1.5 : 0.5,
    );
    void select() => setState(() => _selected = cell);
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: [
        'Row ${row + 1}, column ${column + 1}',
        value == 0 ? 'empty' : style.symbols[value - 1],
        if (given) 'given',
        if (hinted) 'hint, locked',
        if (wrong) 'mistake',
        if (notes != 0)
          'notes ${[for (var i = 0; i < style.symbols.length; i++)
            if (notes & (1 << i) != 0) style.symbols[i]].join(' ')}',
      ].join(', '),
      onTap: select,
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('cell-$cell'),
        behavior: HitTestBehavior.opaque,
        onTap: select,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: background,
            border: Border(
              right: line((column + 1) % style.boxColumns == 0),
              bottom: line((row + 1) % style.boxRows == 0),
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (value != 0)
                Padding(
                  padding: const EdgeInsets.all(3),
                  child: FittedBox(
                    child: Text(
                      style.symbols[value - 1],
                      style: TextStyle(
                        color: foreground,
                        fontWeight: given ? FontWeight.bold : FontWeight.normal,
                        // Marks a mistake without relying on colour.
                        decoration: wrong ? TextDecoration.lineThrough : null,
                        decorationColor: foreground,
                        decorationThickness: 2,
                      ),
                    ),
                  ),
                )
              else if (notes != 0)
                _Notes(notes: notes, symbols: style.symbols, color: foreground),
              if (hinted)
                Align(
                  alignment: Alignment.topRight,
                  child: Icon(Icons.lock, size: 8, color: foreground),
                ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _keys(bool editable) {
    final keys = [
      for (var value = 1; value <= style.symbols.length; value++)
        _key(
          value,
          Text(style.symbols[value - 1]),
          '${_noting ? 'Note' : 'Enter'} ${style.symbols[value - 1]}',
          editable,
        ),
      _key(0, const Icon(Icons.backspace_outlined), 'Erase', editable),
    ];
    return [
      for (var i = 0; i < keys.length; i += style.keysPerRow)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(children: keys.sublist(i, i + style.keysPerRow)),
        ),
    ];
  }

  Widget _key(int value, Widget child, String label, bool enabled) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Semantics(
        container: true,
        button: true,
        enabled: enabled,
        label: label,
        onTap: enabled ? () => _enter(value) : null,
        excludeSemantics: true,
        child: FilledButton.tonal(
          key: ValueKey('key-$value'),
          style: FilledButton.styleFrom(
            padding: EdgeInsets.zero,
            minimumSize: const Size(0, 44),
          ),
          onPressed: enabled ? () => _enter(value) : null,
          child: FittedBox(fit: BoxFit.scaleDown, child: child),
        ),
      ),
    ),
  );
}

class _Notes extends StatelessWidget {
  const _Notes({
    required this.notes,
    required this.symbols,
    required this.color,
  });

  final int notes;
  final List<String> symbols;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var row = 0; row < 3; row++)
        Expanded(
          child: Row(
            children: [
              for (var i = row * 3; i < row * 3 + 3; i++)
                Expanded(
                  child: i < symbols.length && notes & (1 << i) != 0
                      ? FittedBox(
                          child: Text(
                            symbols[i],
                            style: TextStyle(color: color),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
            ],
          ),
        ),
    ],
  );
}

/// A few cells in a row, for a how-to-play picture. [marked] gets a ring.
class ExampleCells extends StatelessWidget {
  const ExampleCells(this.cells, {super.key, this.marked});

  final List<String> cells;
  final int? marked;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // Scaled down where the dialog is narrower than the cells.
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, text) in cells.indexed)
            Container(
              width: 24,
              height: 32,
              decoration: BoxDecoration(
                color: i == marked
                    ? colors.primaryContainer
                    : colors.surfaceContainerHighest,
                border: Border.all(
                  color: i == marked ? colors.tertiary : colors.outlineVariant,
                  width: i == marked ? 3 : 1,
                ),
              ),
              padding: const EdgeInsets.all(2),
              child: FittedBox(
                child: Text(text, style: TextStyle(color: colors.onSurface)),
              ),
            ),
        ],
      ),
    );
  }
}
