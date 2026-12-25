import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../core/bridges.dart';
import '../core/bridges_kind.dart';
import '../core/hint.dart';
import '../core/puzzle.dart';
import '../l10n/gen/app_localizations.dart';
import 'accents.dart';
import 'board_colors.dart';
import 'board_labels.dart';
import 'game_actions.dart';
import 'hint_panel.dart';
import 'play_helper.dart';
import 'puzzle_view.dart';

class BridgesView extends PuzzleView<BridgesPuzzle, BridgeMove> {
  const BridgesView();

  @override
  PuzzleKind<BridgesPuzzle, BridgeMove> get kind => bridgesKind;

  @override
  String get icon => 'bridges';

  @override
  PuzzleAccent get accent => PuzzleAccent.bridges;

  @override
  List<String> howTo(AppLocalizations l10n) => const [
    'Bridges is a sea of numbered islands. Easy is 7 by 7, medium 9 by 9, '
        'hard 10 by 10.',
    'Goal: join the islands with straight bridges, across or down, so that '
        'each island has as many bridges as its number. At most two bridges '
        'join the same pair, bridges never cross, and in the end you can get '
        'from every island to every other. There is one solution, and you '
        'never need to guess.',
    'Tap between two islands to change the bridges there: one, two, none. Or '
        'drag from an island towards its neighbour to add one.',
    'A mistake is an island with more bridges than its number, or a group of '
        'full islands cut off from the rest. It is marked and counted once, '
        'only if it is still so about 1 second later or when you go to another '
        'line. Hint explains the next bridge logic can find; Fill it in then '
        'builds it and locks it there. A hint counts when it is shown.',
    'Undo takes back your last change. Restart clears your bridges and keeps '
        'hinted ones. Neither lowers your time, mistakes or hints.',
  ];

  @override
  Widget example(BuildContext context) => Semantics(
    label:
        'Example: an island numbered 2 with one bridge to the island on its '
        'right and one to the island below, each numbered 1.',
    excludeSemantics: true,
    child: Column(
      children: [
        const Text('The 2 has two bridges.', textAlign: TextAlign.center),
        const SizedBox(height: 8),
        SizedBox(
          width: 120,
          height: 120,
          child: CustomPaint(
            painter: _BridgesPainter(
              map: bridgesMapOf('2.1...1..'),
              bridges: const [1, 1],
              colors: Theme.of(context).colorScheme,
            ),
          ),
        ),
      ],
    ),
  );

  static final _completeHelper = PlayHelper(
    'complete_islands',
    (_) => 'Dim finished islands',
    (_) =>
        'Fades an island once it has as many bridges as its number. It only '
        'counts your own bridges, never the solution.',
  );

  @override
  bool get hostsGameActions => true;

  @override
  List<PlayHelper> get helpers => [_completeHelper];

  @override
  Widget board(
    PuzzleRules<BridgeMove> rules,
    ValueChanged<BridgeMove> onMove,
    bool Function(PlayHelper helper) isOn,
  ) => BridgesBoard(
    rules: rules as BridgesRules,
    onMove: onMove,
    dimComplete: isOn(_completeHelper),
  );

  @override
  Widget readOnlyBoard(PuzzleRules<BridgeMove> rules) => BridgesBoard(
    rules: rules as BridgesRules,
    onMove: (_) {},
    readOnly: true,
  );
}

/// The islands and bridges, the hint panel and the action row.
class BridgesBoard extends StatefulWidget {
  const BridgesBoard({
    super.key,
    required this.rules,
    required this.onMove,
    this.dimComplete = false,
    this.readOnly = false,
  });

  final BridgesRules rules;
  final ValueChanged<BridgeMove> onMove;
  final bool dimComplete;

  /// Only the board: no hint panel or action row.
  final bool readOnly;

  @override
  State<BridgesBoard> createState() => _BridgesBoardState();
}

class _BridgesBoardState extends State<BridgesBoard> {
  Offset _dragStart = Offset.zero;
  Offset _dragEnd = Offset.zero;

  BridgesRules get rules => widget.rules;
  BridgesMap get map => rules.map;

  Offset _centre(int island, double cell) =>
      Offset((map.column(island) + 0.5) * cell, (map.row(island) + 0.5) * cell);

  /// The island under [point], or null.
  int? _islandAt(Offset point, double cell) {
    for (var i = 0; i < map.islands; i++) {
      if ((_centre(i, cell) - point).distance <= cell / 2) return i;
    }
    return null;
  }

  /// The line whose gap [point] is in: anywhere within half a cell of it.
  /// Where two cross, one that can still be built wins, then the nearer.
  int? _edgeAt(Offset point, double cell) {
    int? best;
    var bestScore = double.infinity;
    for (var e = 0; e < map.edges.length; e++) {
      final (a, b) = map.edges[e];
      final rect = Rect.fromPoints(_centre(a, cell), _centre(b, cell));
      final across = map.horizontal(e);
      final along = across ? point.dx : point.dy;
      final from = across ? rect.left : rect.top;
      final to = across ? rect.right : rect.bottom;
      final off = across
          ? (point.dy - rect.top).abs()
          : (point.dx - rect.left).abs();
      if (along < from || along > to || off > cell / 2) continue;
      final score = off + (map.blocked(rules.bridges, e) ? cell : 0);
      if (score < bestScore) {
        best = e;
        bestScore = score;
      }
    }
    return best;
  }

  void _move(int edge, int count) {
    widget.onMove(BridgeMove(edge, count));
    setState(() {});
  }

  /// One, two, then back to none (or to what a hint locked there).
  void _cycle(int edge) {
    final count = rules.bridges[edge];
    _move(edge, count >= 2 ? rules.floors[edge] : count + 1);
  }

  /// Adds a bridge from the island the drag started on, the way it went.
  void _dragged(double cell) {
    final island = _islandAt(_dragStart, cell);
    final way = _dragEnd - _dragStart;
    if (island == null || max(way.dx.abs(), way.dy.abs()) < cell / 2) return;
    final across = way.dx.abs() > way.dy.abs();
    for (final e in map.edgesOf[island]) {
      if (map.horizontal(e) != across) continue;
      final to = _centre(map.other(e, island), cell) - _centre(island, cell);
      if ((across ? to.dx * way.dx : to.dy * way.dy) > 0 &&
          rules.bridges[e] < 2) {
        _move(e, rules.bridges[e] + 1);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final game = GameActions.maybeOf(context);
    final open = widget.readOnly ? null : game?.openHint;
    final board = AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, box) => _sea(context, box.maxWidth / map.size, open),
      ),
    );
    if (widget.readOnly) return board;
    return Column(
      children: [
        board,
        const SizedBox(height: 8),
        // The hint panel's space is always there, so nothing moves.
        SizedBox(
          height: 176,
          width: double.infinity,
          child: open == null
              ? const Center(
                  child: Text(
                    'Tap between islands, or drag from one.',
                    textAlign: TextAlign.center,
                  ),
                )
              : HintPanel(
                  hint: open,
                  onFill: game!.onFillHint!,
                  onClose: game.onCloseHint!,
                ),
        ),
        const SizedBox(height: 8),
        ActionRow(
          children: [
            IconButton.outlined(
              tooltip: AppLocalizations.of(context).hintTooltip,
              icon: const Icon(Icons.lightbulb_outline),
              onPressed: game?.onHint,
            ),
          ],
        ),
      ],
    );
  }

  Widget _sea(BuildContext context, double cell, HintExplanation? open) {
    final hintEdge = open?.args['edge'] as int?;
    final l10n = AppLocalizations.of(context);
    final painter = _BridgesPainter(
      map: map,
      bridges: List.of(rules.bridges),
      floors: List.of(rules.floors),
      wrong: {
        for (var e = 0; e < map.edges.length; e++)
          if (rules.isFlagged(e)) e,
      },
      dimComplete: widget.dimComplete,
      hint: open,
      colors: Theme.of(context).colorScheme,
    );
    // Invisible boxes that name every line and island, for screen readers.
    final parts = <Widget>[
      for (var e = 0; e < map.edges.length; e++)
        Positioned.fromRect(
          rect: Rect.fromPoints(
            _centre(map.edges[e].$1, cell),
            _centre(map.edges[e].$2, cell),
          ).inflate(cell / 2),
          child: Center(
            child: Semantics(
              key: ValueKey('edge-$e'),
              container: true,
              button: !widget.readOnly,
              label: spokenList(l10n, [
                l10n.bridgeLine(
                  map.row(map.edges[e].$1) + 1,
                  map.column(map.edges[e].$1) + 1,
                  map.row(map.edges[e].$2) + 1,
                  map.column(map.edges[e].$2) + 1,
                ),
                l10n.bridgeCount(rules.bridges[e]),
                if (rules.floors[e] > 0) l10n.cellHintLocked,
                if (rules.isFlagged(e)) l10n.cellMistake,
                if (hintEdge == e) l10n.cellHintTarget,
              ]),
              onTap: widget.readOnly ? null : () => _cycle(e),
              child: SizedBox.square(dimension: cell * 0.8),
            ),
          ),
        ),
      for (var i = 0; i < map.islands; i++)
        Positioned.fromRect(
          rect: Rect.fromCircle(center: _centre(i, cell), radius: cell / 2),
          child: Semantics(
            key: ValueKey('island-$i'),
            container: true,
            label: spokenList(l10n, [
              l10n.islandAt(map.row(i) + 1, map.column(i) + 1),
              l10n.islandNumber(map.numbers[i]),
              l10n.bridgeCount(map.numbers[i] - map.need(rules.bridges, i)),
              if (widget.dimComplete && map.need(rules.bridges, i) == 0)
                l10n.islandComplete,
              if (map.need(rules.bridges, i) < 0) l10n.islandTooMany,
              if (open?.evidence.contains(i) ?? false)
                l10n.cellHintEvidence
              else if (open?.focus.contains(i) ?? false)
                l10n.cellHintFocus,
            ]),
            child: const SizedBox.expand(),
          ),
        ),
    ];
    final sea = CustomPaint(
      key: const ValueKey('bridges-sea'),
      painter: painter,
      child: Stack(children: parts),
    );
    if (widget.readOnly) return sea;
    return RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      gestures: {
        TapGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
              TapGestureRecognizer.new,
              (tap) => tap.onTapUp = (details) {
                final point = details.localPosition;
                if (_islandAt(point, cell) != null) return;
                final edge = _edgeAt(point, cell);
                if (edge != null) _cycle(edge);
              },
            ),
        _IslandDrag: GestureRecognizerFactoryWithHandlers<_IslandDrag>(
          _IslandDrag.new,
          (drag) => drag
            ..onIsland = ((point) => _islandAt(point, cell) != null)
            ..onDown = (details) {
              _dragStart = _dragEnd = details.localPosition;
            }
            ..onUpdate = (details) {
              _dragEnd = details.localPosition;
            }
            ..onEnd = (_) => _dragged(cell),
        ),
      },
      child: sea,
    );
  }
}

/// A drag that starts on an island. It claims the pointer at once, so that the
/// page does not scroll instead.
class _IslandDrag extends PanGestureRecognizer {
  bool Function(Offset point) onIsland = (_) => false;

  @override
  bool isPointerAllowed(PointerEvent event) =>
      onIsland(event.localPosition) && super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

class _BridgesPainter extends CustomPainter {
  const _BridgesPainter({
    required this.map,
    required this.bridges,
    required this.colors,
    this.floors = const [],
    this.wrong = const {},
    this.dimComplete = false,
    this.hint,
  });

  final BridgesMap map;
  final List<int> bridges;
  final List<int> floors;
  final Set<int> wrong;
  final bool dimComplete;
  final HintExplanation? hint;
  final ColorScheme colors;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / map.size;
    Offset centre(int i) =>
        Offset((map.column(i) + 0.5) * cell, (map.row(i) + 0.5) * cell);
    final width = max(2.0, cell * 0.07);
    Paint stroke(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    final hintEdge = hint?.args['edge'] as int?;
    for (var e = 0; e < map.edges.length; e++) {
      final from = centre(map.edges[e].$1);
      final to = centre(map.edges[e].$2);
      final side = map.horizontal(e)
          ? Offset(0, cell * 0.12)
          : Offset(cell * 0.12, 0);
      final ink = stroke(bridgeInk(colors, wrong: wrong.contains(e)), width);
      if (bridges[e] == 1) canvas.drawLine(from, to, ink);
      if (bridges[e] == 2) {
        canvas.drawLine(from - side, to - side, ink);
        canvas.drawLine(from + side, to + side, ink);
      }
      final middle = (from + to) / 2;
      // A mistake is crossed through, so it never relies on colour.
      if (wrong.contains(e)) {
        final r = cell * 0.22;
        canvas.drawLine(middle - Offset(r, r), middle + Offset(r, r), ink);
        canvas.drawLine(middle - Offset(r, -r), middle + Offset(r, -r), ink);
      }
      // A knot marks bridges a hint has locked.
      if (floors.isNotEmpty && floors[e] > 0) {
        canvas.drawRect(
          Rect.fromCircle(center: middle, radius: cell * 0.1),
          Paint()..color = bridgeInk(colors),
        );
      }
      // The line a hint is about, dashed, beside what is there.
      if (e == hintEdge) {
        final dashes = stroke(bridgeInk(colors, hint: true), width);
        final length = (to - from).distance;
        final unit = (to - from) / length;
        for (var d = cell / 2; d < length - cell / 2; d += cell * 0.3) {
          for (final offset in [side * 2.2, -side * 2.2]) {
            canvas.drawLine(
              from + unit * d + offset,
              from + unit * min(d + cell * 0.18, length - cell / 2) + offset,
              dashes,
            );
          }
        }
      }
    }
    for (var i = 0; i < map.islands; i++) {
      final need = map.need(bridges, i);
      final look = islandLook(
        colors,
        complete: dimComplete && need == 0,
        over: need < 0,
        hintFocus: hint?.focus.contains(i) ?? false,
        hintEvidence: hint?.evidence.contains(i) ?? false,
      );
      final radius = cell * 0.42;
      canvas.drawCircle(centre(i), radius, Paint()..color = look.background);
      canvas.drawCircle(
        centre(i),
        radius - look.outlineWidth / 2,
        stroke(look.outline!, look.outlineWidth),
      );
      final number = TextPainter(
        text: TextSpan(
          text: '${map.numbers[i]}',
          style: TextStyle(
            color: look.foreground,
            fontFamily: 'Nunito',
            fontSize: cell * 0.5,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      number.paint(
        canvas,
        centre(i) - Offset(number.width / 2, number.height / 2),
      );
      number.dispose();
    }
  }

  // The lists are copies, made anew on every build.
  @override
  bool shouldRepaint(_BridgesPainter old) => true;
}
