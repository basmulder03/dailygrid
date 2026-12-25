import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../core/grid.dart';
import '../core/grid_rules.dart';
import '../core/hint.dart';
import '../l10n/gen/app_localizations.dart';
import 'board_colors.dart';
import 'board_labels.dart';
import 'buttons.dart';
import 'game_actions.dart';
import 'hint_panel.dart';
import 'hint_text.dart';

/// Drawn marks that stand in for the symbol text, for puzzles whose symbols are
/// pictures (Crowns). Each is painted in the colour it is given, which has been
/// checked against the cell.
class CellGlyphs {
  const CellGlyphs({
    required this.value,
    required this.note,
    required this.cross,
  });

  /// The entered symbol; [struck] when it is a mistake.
  final Widget Function(Color color, bool struck) value;

  /// A pencil note.
  final Widget Function(Color color) note;

  /// What a helper shows in a cell without being asked: smaller than a note.
  final Widget Function(Color color) cross;
}

/// How the grid of one puzzle looks.
class GridStyle {
  const GridStyle({
    required this.size,
    required this.symbols,
    required this.boxRows,
    required this.boxColumns,
    this.keysPerRow = 5,
    this.reserveCounts = false,
    this.regions,
    this.glyphs,
    this.spoken,
  });

  /// Cells along each side.
  final int size;

  /// The text of the values 1, 2 and so on.
  final List<String> symbols;

  /// Heavier lines every so many rows and columns.
  final int boxRows;
  final int boxColumns;
  final int keysPerRow;

  /// Keep a slim strip under the grid for the counts of the selected row and
  /// column, whether they are shown or not, so the layout never changes.
  final bool reserveCounts;

  /// The region number of every cell, if the grid has regions of any shape
  /// instead of boxes: they get heavy borders and a letter in their first cell.
  final List<int>? regions;
  final CellGlyphs? glyphs;

  /// The words for a single drawn symbol; null names the symbols.
  final SpokenMarks? spoken;
}

/// The spoken labels of a grid whose symbol and pencil note are drawn marks.
class SpokenMarks {
  const SpokenMarks({required this.value, required this.note});

  final String Function(AppLocalizations l10n) value;

  /// What a pencil note means.
  final String Function(AppLocalizations l10n) note;
}

/// Which play helpers a grid shows. They only read the board as it is on
/// screen, never the solution.
class GridHelpers {
  const GridHelpers({
    this.peers = false,
    this.sameDigit = false,
    this.fullKeys = false,
    this.clearNotes = false,
    this.conflicts = false,
    this.counts = false,
    this.complete = false,
    this.triples = false,
    this.autoCross = false,
  });

  /// Shade the row, column and box (if the grid has boxes) of the selection.
  final bool peers;

  /// Shade the cells holding the selected cell's digit.
  final bool sameDigit;

  /// Disable the key of a digit that is on the board as often as the grid is
  /// wide.
  final bool fullKeys;

  /// Take a digit off the notes of its peers when it is entered.
  final bool clearNotes;

  /// Mark entries that repeat in a row, column or box.
  final bool conflicts;

  /// Show what the selected row and column still need of every symbol.
  final bool counts;

  /// Grey out rows and columns that are full and break no rule.
  final bool complete;

  /// Mark three equal symbols in a row.
  final bool triples;

  /// Show a cross in the empty cells that the symbol-1 entries rule out by
  /// their row, column, region and touching cells. Display only.
  final bool autoCross;
}

/// A grid, the keys that fill its selected cell, and the hint button. Tapping a
/// cell only selects it, so nothing counts until a key is chosen. With
/// [tapCycles] the cells are the only input: no keys and no notes toggle.
class GridBoard extends StatefulWidget {
  const GridBoard({
    super.key,
    required this.rules,
    required this.style,
    required this.onMove,
    this.helpers = const GridHelpers(),
    this.readOnly = false,
    this.tapCycles = false,
    this.swipeCrosses = false,
  });

  final GridRules rules;
  final GridStyle style;
  final ValueChanged<GridMove> onMove;
  final GridHelpers helpers;

  /// Only the grid: no counts, hint text, keys or action row.
  final bool readOnly;

  /// Tapping a cell also changes it, one move a tap: from empty through the
  /// pencil note, if the rules allow notes, then each symbol, and back.
  final bool tapCycles;

  /// A swipe from an empty cell crosses out the empty cells it passes, and one
  /// from a cross removes crosses. The page does not scroll meanwhile.
  final bool swipeCrosses;

  @override
  State<GridBoard> createState() => _GridBoardState();
}

class _GridBoardState extends State<GridBoard> {
  int? _selected;

  /// A digit chosen on the number pad, which the same-digit helper shows.
  int? _padDigit;
  bool _noting = false;

  /// The explained hint whose target was last selected.
  HintExplanation? _seenHint;

  /// What the swipe under way does: 1 paints crosses, 0 erases them, null
  /// nothing.
  int? _swipeValue;

  /// Where the swipe was last, on the grid.
  Offset _swipeAt = Offset.zero;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final hint = GameActions.maybeOf(context)?.openHint;
    if (hint != null && !identical(hint, _seenHint)) {
      // Mark the target cell, so it is the one the eye finds first.
      _selected = hint.cell;
      _padDigit = null;
    }
    _seenHint = hint;
  }

  GridRules get rules => widget.rules;
  GridStyle get style => widget.style;
  GridHelpers get helpers => widget.helpers;

  /// The cells that share a row, column or box with [cell].
  Set<int> _peers(int cell) {
    final size = style.size;
    final row = cell ~/ size;
    final column = cell % size;
    final boxes = style.boxRows < size;
    return {
      for (var i = 0; i < size; i++) ...[row * size + i, i * size + column],
      if (boxes)
        for (var r = 0; r < style.boxRows; r++)
          for (var c = 0; c < style.boxColumns; c++)
            (row ~/ style.boxRows * style.boxRows + r) * size +
                column ~/ style.boxColumns * style.boxColumns +
                c,
    }..remove(cell);
  }

  /// The cells of row [index] when [rows], else of column [index].
  List<int> _line(int index, bool rows) => [
    for (var i = 0; i < style.size; i++)
      rows ? index * style.size + i : i * style.size + index,
  ];

  /// Entries that repeat a digit among their peers, or sit in three equal in
  /// a row. Only what is on the board counts, bar an entry just changed.
  Set<int> _conflicts() {
    final cells = rules.markable;
    final found = <int>{};
    if (helpers.conflicts) {
      for (var cell = 0; cell < cells.length; cell++) {
        if (cells[cell] != 0 &&
            _peers(cell).any((peer) => cells[peer] == cells[cell])) {
          found.add(cell);
        }
      }
    }
    if (helpers.triples) {
      for (final rows in [true, false]) {
        for (var index = 0; index < style.size; index++) {
          final line = _line(index, rows);
          for (var i = 0; i + 2 < line.length; i++) {
            final value = cells[line[i]];
            if (value != 0 &&
                cells[line[i + 1]] == value &&
                cells[line[i + 2]] == value) {
              found.addAll(line.sublist(i, i + 3));
            }
          }
        }
      }
    }
    return found;
  }

  /// Whether every cell of [line] is filled, with the symbols evenly shared.
  bool _balanced(List<int> line) {
    final cells = rules.cells;
    final each = line.length ~/ style.symbols.length;
    return style.symbols.length * each == line.length &&
        [for (final cell in line) cells[cell]].every((v) => v != 0) &&
        [
          for (var v = 1; v <= style.symbols.length; v++)
            line.where((cell) => cells[cell] == v).length,
        ].every((n) => n == each);
  }

  bool _hasTriple(List<int> line) {
    final cells = rules.cells;
    for (var i = 0; i + 2 < line.length; i++) {
      final value = cells[line[i]];
      if (value != 0 &&
          cells[line[i + 1]] == value &&
          cells[line[i + 2]] == value) {
        return true;
      }
    }
    return false;
  }

  /// The cells of rows and columns that are full and break no rule: evenly
  /// shared symbols, no three equal in a row, and no identical full line of
  /// the same direction. Whatever the other helpers are set to.
  Set<int> _completeCells() {
    final cells = rules.cells;
    final done = <int>{};
    for (final rows in [true, false]) {
      final lines = [for (var i = 0; i < style.size; i++) _line(i, rows)];
      final filled = [
        for (final line in lines)
          [for (final cell in line) cells[cell]].every((v) => v != 0),
      ];
      for (var i = 0; i < lines.length; i++) {
        if (!_balanced(lines[i]) || _hasTriple(lines[i])) continue;
        var twin = false;
        for (var j = 0; j < lines.length && !twin; j++) {
          twin =
              j != i &&
              filled[j] &&
              [
                for (var k = 0; k < style.size; k++) k,
              ].every((k) => cells[lines[i][k]] == cells[lines[j][k]]);
        }
        if (!twin) done.addAll(lines[i]);
      }
    }
    return done;
  }

  /// The empty cells that the entered crowns rule out, wrong or not: their
  /// row, column, region and the cells touching them. Only what is on the board
  /// counts, never the solution.
  Set<int> _crossed() {
    final regions = style.regions;
    if (!helpers.autoCross || regions == null) return const {};
    final size = style.size;
    final cells = rules.cells;
    final out = <int>{};
    for (var crown = 0; crown < cells.length; crown++) {
      if (cells[crown] != 1) continue;
      final row = crown ~/ size;
      final column = crown % size;
      for (var cell = 0; cell < cells.length; cell++) {
        final r = cell ~/ size;
        final c = cell % size;
        if (cell != crown &&
            (r == row ||
                c == column ||
                regions[cell] == regions[crown] ||
                ((r - row).abs() <= 1 && (c - column).abs() <= 1))) {
          out.add(cell);
        }
      }
    }
    return out;
  }

  bool _keyFull(int value) =>
      helpers.fullKeys &&
      value != 0 &&
      rules.cells.where((v) => v == value).length >= style.size;

  void _enter(int value) {
    _padDigit = value == 0 ? null : value;
    final cell = _selected;
    if (cell == null || rules.isLocked(cell)) {
      setState(() {});
      return;
    }
    if (helpers.clearNotes &&
        !_noting &&
        value != 0 &&
        !rules.isLocked(cell) &&
        rules.cells[cell] != value) {
      // Before the move, so that it is saved with it.
      for (final peer in _peers(cell)) {
        rules.clearNote(peer, value);
      }
    }
    widget.onMove(
      _noting && value != 0
          ? GridMove.note(cell, value)
          : GridMove.enter(cell, value),
    );
    setState(() {});
  }

  /// The next step of [cell] under [GridBoard.tapCycles].
  void _cycle(int cell) {
    final value = rules.cells[cell];
    widget.onMove(
      value == 0 && rules.notesAllowed && rules.notes[cell] == 0
          ? GridMove.note(cell, 1)
          : GridMove.enter(cell, (value + 1) % (style.symbols.length + 1)),
    );
  }

  void _hint() {
    final show = GameActions.maybeOf(context)?.onHint;
    if (show != null) {
      show();
      return;
    }
    widget.onMove(const GridMove.hint());
    setState(() {
      _selected = rules.lastHint?.cell ?? _selected;
      _padDigit = null;
    });
  }

  int? _cellAt(Offset point, double side) {
    if (point.dx < 0 || point.dy < 0 || point.dx >= side || point.dy >= side) {
      return null;
    }
    final cell = side / style.size;
    return point.dy ~/ cell * style.size + point.dx ~/ cell;
  }

  void _swipeStart(Offset point, double side) {
    _swipeAt = point;
    _swipeValue = null;
    final cell = _cellAt(point, side);
    final game = GameActions.maybeOf(context);
    if (cell == null ||
        game?.openHint != null ||
        rules.isLocked(cell) ||
        rules.cells[cell] != 0) {
      return;
    }
    // As for a tap, which settles an entry left pending elsewhere.
    game?.onSelect?.call(cell);
    _swipeValue = rules.notes[cell] == 0 ? 1 : 0;
    widget.onMove(GridMove.cross(cell, _swipeValue!));
    setState(() {
      _selected = cell;
      _padDigit = null;
    });
  }

  void _swipeTo(Offset point, double side) {
    final value = _swipeValue;
    if (value == null || GameActions.maybeOf(context)?.openHint != null) return;
    // In short steps, so that a fast finger skips no cell.
    final from = _swipeAt;
    final steps = ((point - from).distance / (side / style.size / 8)).ceil();
    for (var i = 1; i <= steps; i++) {
      final cell = _cellAt(Offset.lerp(from, point, i / steps)!, side);
      if (cell == null ||
          rules.isLocked(cell) ||
          rules.cells[cell] != 0 ||
          rules.notes[cell] & 1 == value) {
        continue;
      }
      widget.onMove(GridMove.cross(cell, value, join: true));
      setState(() {});
    }
    _swipeAt = point;
  }

  Widget _swipeable(Widget grid) => LayoutBuilder(
    builder: (context, constraints) {
      final side = constraints.maxWidth;
      return RawGestureDetector(
        excludeFromSemantics: true,
        gestures: {
          if (GameActions.maybeOf(context)?.openHint == null)
            _Swipe: GestureRecognizerFactoryWithHandlers<_Swipe>(
              _Swipe.new,
              (swipe) => swipe
                ..dragStartBehavior = DragStartBehavior.down
                ..onStart = ((d) => _swipeStart(d.localPosition, side))
                ..onUpdate = ((d) => _swipeTo(d.localPosition, side)),
            ),
        },
        child: grid,
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final selected = _selected;
    final editable = selected != null && !rules.isLocked(selected);
    final game = GameActions.maybeOf(context);
    final hint = rules.lastHint;
    final open = game?.openHint;
    final focus = {...?open?.focus, ...?open?.eliminated};
    final evidence = {...?open?.evidence};
    final conflicts = _conflicts();
    final greyed = helpers.complete ? _completeCells() : const <int>{};
    final crossed = _crossed();
    final peers = selected != null && helpers.peers
        ? _peers(selected)
        : const <int>{};
    final digit = _padDigit ?? (selected == null ? 0 : rules.cells[selected]);
    final grid = Container(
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
                    Expanded(
                      child: _cell(
                        row * style.size + column,
                        conflict: conflicts.contains(row * style.size + column),
                        peer: peers.contains(row * style.size + column),
                        greyed: greyed.contains(row * style.size + column),
                        crossed: crossed.contains(row * style.size + column),
                        focus: focus.contains(row * style.size + column),
                        evidence: evidence.contains(row * style.size + column),
                        // An open hint's fills must not be mistaken for it.
                        sameDigit:
                            open == null &&
                            helpers.sameDigit &&
                            digit != 0 &&
                            rules.cells[row * style.size + column] == digit,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
    if (widget.readOnly) return AspectRatio(aspectRatio: 1, child: grid);
    return Column(
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: widget.swipeCrosses ? _swipeable(grid) : grid,
        ),
        if (style.reserveCounts) _countsBar(selected),
        const SizedBox(height: 8),
        if (hint != null && game?.onHint == null)
          Text(
            AppLocalizations.of(context).lastHint(
              techniqueLabel(AppLocalizations.of(context), hint.technique),
              style.spoken?.value(AppLocalizations.of(context)) ??
                  style.symbols[hint.value - 1],
              hint.cell ~/ style.size + 1,
              hint.cell % style.size + 1,
            ),
            textAlign: TextAlign.center,
          ),
        const SizedBox(height: 4),
        if (game?.onHint != null && game?.onFillHint != null)
          _keysOrHint(editable, open, game!)
        else
          ..._keys(editable),
        const SizedBox(height: 8),
        _actions(),
      ],
    );
  }

  /// The keys, which an open hint covers with its panel. The keys stay, hidden,
  /// so the panel has exactly their space, and a little more if they are few,
  /// and nothing around it moves.
  Widget _keysOrHint(bool editable, HintExplanation? open, GameActions game) {
    return ConstrainedBox(
      // Full width even without keys, for the panel.
      constraints: const BoxConstraints(
        minWidth: double.infinity,
        minHeight: 176,
      ),
      child: Stack(
        children: [
          Visibility(
            visible: open == null,
            maintainSize: true,
            maintainState: true,
            maintainAnimation: true,
            child: Column(children: _keys(editable)),
          ),
          if (open != null)
            Positioned.fill(
              child: HintPanel(
                hint: open,
                onFill: game.onFillHint!,
                onClose: game.onCloseHint ?? game.onFillHint!,
              ),
            ),
        ],
      ),
    );
  }

  Widget _actions() => ActionRow(
    children: [
      if (rules.notesAllowed && !widget.tapCycles) _notesButton(),
      IconButton.outlined(
        tooltip: AppLocalizations.of(context).hintTooltip,
        icon: const Icon(Icons.lightbulb_outline),
        onPressed: _hint,
      ),
    ],
  );

  /// Outlined while off; filled, with a check as a cue beyond colour, while on.
  Widget _notesButton() {
    final colors = Theme.of(context).colorScheme;
    final tooltip = AppLocalizations.of(context).notesTooltip;
    void toggle() => setState(() => _noting = !_noting);
    return MergeSemantics(
      child: Semantics(
        toggled: _noting,
        child: _noting
            ? IconButton.filled(
                tooltip: tooltip,
                icon: Badge(
                  // Clear of the pencil.
                  offset: const Offset(8, -8),
                  backgroundColor: colors.surface,
                  largeSize: 14,
                  label: Icon(Icons.check, size: 10, color: colors.onSurface),
                  child: const Icon(Icons.edit),
                ),
                onPressed: toggle,
              )
            : IconButton.outlined(
                tooltip: tooltip,
                icon: const Icon(Icons.edit_outlined),
                onPressed: toggle,
              ),
      ),
    );
  }

  /// What the selected row and column still need, in a strip of fixed height.
  Widget _countsBar(int? selected) {
    const height = 28.0;
    if (selected == null || !helpers.counts) {
      return const SizedBox(height: height);
    }
    final colors = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final cells = rules.markable;
    Widget part(
      String Function(String needs) spoken,
      String Function(String counts) shown,
      List<int> line,
    ) {
      final each = line.length ~/ style.symbols.length;
      // A legal fresh entry counts at once; only an over-full one waits.
      int remaining(int v) {
        final all = each - line.where((cell) => rules.cells[cell] == v).length;
        return all < 0
            ? each - line.where((cell) => cells[cell] == v).length
            : all;
      }

      final left = [
        for (var v = 1; v <= style.symbols.length; v++) remaining(v),
      ];
      final over = [
        for (var v = 1; v <= style.symbols.length; v++)
          line.where((cell) => rules.markable[cell] == v).length,
      ].any((n) => n > each);
      return Expanded(
        child: Semantics(
          label: spoken(
            spokenList(l10n, [
              for (final (i, n) in left.indexed)
                l10n.symbolCount(n, style.symbols[i]),
            ]),
          ),
          excludeSemantics: true,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                shown(
                  [
                    for (final (i, n) in left.indexed)
                      l10n.symbolCountShort(n, style.symbols[i]),
                  ].reduce(l10n.spacedPair),
                ),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: over ? colors.error : colors.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: height,
      child: Row(
        children: [
          part(
            (needs) => l10n.rowNeeds(selected ~/ style.size + 1, needs),
            (counts) => l10n.rowCounts(selected ~/ style.size + 1, counts),
            _line(selected ~/ style.size, true),
          ),
          part(
            (needs) => l10n.columnNeeds(selected % style.size + 1, needs),
            (counts) => l10n.columnCounts(selected % style.size + 1, counts),
            _line(selected % style.size, false),
          ),
        ],
      ),
    );
  }

  Widget _cell(
    int cell, {
    required bool conflict,
    required bool peer,
    required bool sameDigit,
    required bool greyed,
    required bool crossed,
    bool focus = false,
    bool evidence = false,
  }) {
    final colors = Theme.of(context).colorScheme;
    final value = rules.cells[cell];
    final notes = rules.notes[cell];
    final given = rules.isGiven(cell);
    final hinted = rules.isHinted(cell);
    final wrong = rules.deferred ? rules.isFlagged(cell) : rules.isWrong(cell);
    final selected = cell == _selected;
    final regions = style.regions;
    final glyphs = style.glyphs;
    final look = regions != null
        ? crownsLook(
            colors,
            regions[cell],
            selected: selected,
            wrong: wrong,
            hinted: hinted,
            hintFocus: focus,
            hintEvidence: evidence,
          )
        : cellLook(
            colors,
            selected: selected,
            wrong: wrong,
            hinted: hinted,
            sameDigit: sameDigit,
            peer: peer,
            conflict: conflict,
            greyed: greyed,
            given: given,
            hintFocus: focus,
            hintEvidence: evidence,
          );
    final foreground = look.foreground;
    final quiet = greyed && !wrong && !hinted && !selected;
    final row = cell ~/ style.size;
    final column = cell % style.size;
    BorderSide line(bool heavy) => BorderSide(
      color: regions != null && !heavy
          ? regionLine(colors.brightness)
          : boardLine(colors, heavy: heavy),
      width: heavy ? (regions != null ? 3 : 1.5) : 0.75,
    );
    final edgeRight = regions != null
        ? column + 1 == style.size || regions[cell] != regions[cell + 1]
        : (column + 1) % style.boxColumns == 0;
    final edgeBottom = regions != null
        ? row + 1 == style.size || regions[cell] != regions[cell + style.size]
        : (row + 1) % style.boxRows == 0;
    final letter = regions != null && regions.indexOf(regions[cell]) == cell
        ? String.fromCharCode(65 + regions[cell])
        : null;
    final cycles =
        widget.tapCycles &&
        !widget.readOnly &&
        !rules.isLocked(cell) &&
        GameActions.maybeOf(context)?.openHint == null;
    void tap() {
      // Selecting first, which settles an entry left pending elsewhere.
      GameActions.maybeOf(context)?.onSelect?.call(cell);
      if (cycles) _cycle(cell);
      setState(() {
        _selected = cell;
        _padDigit = null;
      });
    }

    final l10n = AppLocalizations.of(context);
    final spoken = style.spoken;

    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: spokenList(l10n, [
        l10n.cellPosition(row + 1, column + 1),
        value == 0
            ? l10n.cellEmpty
            : spoken?.value(l10n) ?? style.symbols[value - 1],
        if (given) l10n.cellGiven,
        if (regions != null)
          l10n.cellRegion(String.fromCharCode(65 + regions[cell])),
        if (hinted) l10n.cellHintLocked,
        if (GameActions.maybeOf(context)?.openHint?.cell == cell)
          l10n.cellHintTarget
        else if (evidence)
          l10n.cellHintEvidence
        else if (focus)
          l10n.cellHintFocus,
        if (wrong) l10n.cellMistake,
        if (conflict) l10n.cellConflict,
        if (notes != 0 && value == 0 && spoken != null)
          spoken.note(l10n)
        else if (notes != 0)
          l10n.cellNotes(
            [
              for (var i = 0; i < style.symbols.length; i++)
                if (notes & (1 << i) != 0) style.symbols[i],
            ].reduce(l10n.spacedPair),
          )
        else if (crossed && value == 0)
          l10n.cellCrossedOut,
      ]),
      onTap: tap,
      // Read as "double tap to change".
      onTapHint: cycles ? l10n.cellTapHint : null,
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('cell-$cell'),
        behavior: HitTestBehavior.opaque,
        onTap: tap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: look.background,
            border: Border(right: line(edgeRight), bottom: line(edgeBottom)),
          ),
          child: Container(
            // Painted over the cell, so it changes no size.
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
                if (value != 0 && glyphs != null)
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: glyphs.value(foreground, wrong),
                  )
                else if (value != 0)
                  Padding(
                    padding: const EdgeInsets.all(3),
                    child: FittedBox(
                      child: Text(
                        style.symbols[value - 1],
                        style: TextStyle(
                          color: foreground,
                          // Greyed cells are lighter but keep their contrast.
                          fontWeight: quiet
                              ? (given ? FontWeight.w500 : FontWeight.w300)
                              : given
                              ? FontWeight.bold
                              : FontWeight.normal,
                          // Marks a mistake without relying on colour.
                          decoration: wrong && conflict
                              ? TextDecoration.combine([
                                  TextDecoration.lineThrough,
                                  TextDecoration.underline,
                                ])
                              : wrong
                              ? TextDecoration.lineThrough
                              : conflict
                              ? TextDecoration.underline
                              : null,
                          decorationColor: wrong ? foreground : colors.error,
                          decorationThickness: wrong ? 2 : 1,
                        ),
                      ),
                    ),
                  )
                else if (notes != 0 && glyphs != null)
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: glyphs.note(foreground),
                  )
                else if (notes != 0)
                  _Notes(
                    notes: notes,
                    symbols: style.symbols,
                    color: foreground,
                  ),
                if (value == 0 && notes == 0 && crossed && glyphs != null)
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: glyphs.cross(regionMuted(colors.brightness)),
                  ),
                if (letter != null)
                  Align(
                    alignment: Alignment.topLeft,
                    child: Padding(
                      padding: const EdgeInsets.all(1),
                      child: FractionallySizedBox(
                        widthFactor: 0.3,
                        heightFactor: 0.3,
                        child: FittedBox(
                          child: Text(
                            letter,
                            key: ValueKey('region-$letter'),
                            style: TextStyle(
                              color: foreground,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (hinted)
                  Align(
                    alignment: Alignment.topRight,
                    child: Icon(Icons.lock, size: 8, color: foreground),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _keys(bool editable) {
    if (widget.tapCycles) return const [];
    final l10n = AppLocalizations.of(context);
    final keys = [
      for (var value = 1; value <= style.symbols.length; value++)
        _key(
          value,
          Text(style.symbols[value - 1]),
          _noting
              ? l10n.keyNote(style.symbols[value - 1])
              : l10n.keyEnter(style.symbols[value - 1]),
          // Without a cell to fill, a digit key still shows its digit.
          (editable || helpers.sameDigit) && !_keyFull(value),
        ),
      _key(0, const Icon(Icons.backspace_outlined), l10n.keyErase, editable),
    ];
    return [
      for (var i = 0; i < keys.length; i += style.keysPerRow)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(children: keys.sublist(i, i + style.keysPerRow)),
        ),
    ];
  }

  Widget _key(int value, Widget child, String label, bool enabled) {
    final colors = Theme.of(context).colorScheme;
    final selected = _selected;
    final shown = _padDigit ?? (selected == null ? 0 : rules.cells[selected]);
    // The digit the same-digit helper is showing.
    final active = helpers.sameDigit && value != 0 && value == shown;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Semantics(
          container: true,
          button: true,
          enabled: enabled,
          selected: active,
          label: label,
          onTap: enabled ? () => _enter(value) : null,
          excludeSemantics: true,
          child: FilledButton.tonal(
            key: ValueKey('key-$value'),
            style: active
                ? keyButtonStyle.copyWith(
                    side: WidgetStateProperty.resolveWith(
                      (states) => states.contains(WidgetState.focused)
                          ? BorderSide(color: colors.primary, width: 2)
                          : BorderSide(
                              color: colors.onSecondaryContainer,
                              width: 3,
                            ),
                    ),
                    textStyle: const WidgetStatePropertyAll(
                      TextStyle(
                        fontFamily: 'Nunito',
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  )
                : keyButtonStyle,
            onPressed: enabled ? () => _enter(value) : null,
            child: FittedBox(fit: BoxFit.scaleDown, child: child),
          ),
        ),
      ),
    );
  }
}

/// A drag over the grid. It wins over the page's scrolling, which waits for the
/// same distance but only upwards or downwards, and leaves a tap to the cell.
class _Swipe extends PanGestureRecognizer {
  /// One finger at a time, or the line would jump between two.
  int? _finger;

  @override
  bool isPointerAllowed(PointerEvent event) =>
      _finger == null && super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _finger = event.pointer;
    super.addAllowedPointer(event);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _finger = null;
    super.didStopTrackingLastPointer(pointer);
  }

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) => globalDistanceMoved.abs() > (deviceTouchSlop ?? kTouchSlop);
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
  Widget build(BuildContext context) => Padding(
    // Keeps the digits off the cell's lines.
    padding: const EdgeInsets.all(3),
    child: Column(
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
                              // No line spacing: the digit fills its place.
                              style: TextStyle(color: color, height: 1),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
              ],
            ),
          ),
      ],
    ),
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
                  color: i == marked
                      ? colors.tertiary
                      : boardLine(colors, heavy: false),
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
