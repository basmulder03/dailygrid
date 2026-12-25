import 'dart:math';

import 'package:flutter/material.dart';

import '../core/crowns.dart';
import '../core/crowns_kind.dart';
import '../core/grid.dart';
import '../core/grid_rules.dart';
import '../core/puzzle.dart';
import '../l10n/gen/app_localizations.dart';
import 'accents.dart';
import 'board_colors.dart';
import 'grid_board.dart';
import 'play_helper.dart';
import 'puzzle_view.dart';

/// A crown, filled, in [color]; with a line through it if [struck].
class _CrownPainter extends CustomPainter {
  const _CrownPainter(this.color, this.struck);

  final Color color;
  final bool struck;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    Offset p(double x, double y) => Offset(x * w, y * h);
    final crown = Path()
      ..moveTo(p(0.1, 0.8).dx, p(0.1, 0.8).dy)
      ..lineTo(p(0.04, 0.28).dx, p(0.04, 0.28).dy)
      ..lineTo(p(0.3, 0.5).dx, p(0.3, 0.5).dy)
      ..lineTo(p(0.5, 0.16).dx, p(0.5, 0.16).dy)
      ..lineTo(p(0.7, 0.5).dx, p(0.7, 0.5).dy)
      ..lineTo(p(0.96, 0.28).dx, p(0.96, 0.28).dy)
      ..lineTo(p(0.9, 0.8).dx, p(0.9, 0.8).dy)
      ..close();
    canvas.drawPath(
      crown,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill,
    );
    // The band under the crown, apart from it.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(0.1 * w, 0.86 * h, 0.9 * w, 0.95 * h),
        Radius.circular(0.03 * w),
      ),
      Paint()..color = color,
    );
    if (struck) {
      canvas.drawLine(
        p(0.0, 0.05),
        p(1.0, 1.0),
        Paint()
          ..color = color
          ..strokeWidth = max(1.5, 0.09 * w)
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_CrownPainter old) =>
      old.color != color || old.struck != struck;
}

/// A cross: bold for a pencil note ("no crown here"), slimmer and smaller for
/// the helper's.
class _CrossPainter extends CustomPainter {
  const _CrossPainter(this.color, {required this.inset, required this.width});

  final Color color;
  final double inset;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final a = inset * size.width;
    final b = inset * size.height;
    final paint = Paint()
      ..color = color
      ..strokeWidth = max(1.2, width * size.width)
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(a, b),
      Offset(size.width - a, size.height - b),
      paint,
    );
    canvas.drawLine(
      Offset(size.width - a, b),
      Offset(a, size.height - b),
      paint,
    );
  }

  @override
  bool shouldRepaint(_CrossPainter old) =>
      old.color != color || old.inset != inset || old.width != width;
}

Widget _crown(Color color, bool struck) => CustomPaint(
  size: const Size(24, 24),
  painter: _CrownPainter(color, struck),
);

Widget _note(Color color) => CustomPaint(
  size: const Size(24, 24),
  painter: _CrossPainter(color, inset: 0.18, width: 0.1),
);

Widget _autoCross(Color color) => CustomPaint(
  size: const Size(24, 24),
  painter: _CrossPainter(color, inset: 0.3, width: 0.05),
);

const _glyphs = CellGlyphs(value: _crown, note: _note, cross: _autoCross);

class CrownsView extends PuzzleView<CrownsPuzzle, GridMove> {
  const CrownsView();

  @override
  PuzzleKind<CrownsPuzzle, GridMove> get kind => crownsKind;

  @override
  String get icon => 'crowns';

  @override
  PuzzleAccent get accent => PuzzleAccent.crowns;

  @override
  List<String> howTo(AppLocalizations l10n) => const [
    'Crowns is a square grid split into coloured regions, each with a letter '
        'in its first cell and a thick border. Easy is 6 by 6 with six '
        'regions, medium 7 by 7, hard 8 by 8.',
    'Goal: place one crown in every row, every column and every region. '
        'Crowns never touch, not even corner to corner. There is one '
        'solution, and you never need to guess.',
    'Tap a cell to change it: empty, cross, crown and empty again. A cross '
        'is a note for "no crown here" and never a mistake. The keys and '
        'Notes work too. Hinted cells do not change.',
    'Swipe from an empty cell to cross out every empty cell you pass, or from '
        'a cross to erase crosses. Crowns and hinted cells are left alone. One '
        'Undo takes back the whole swipe.',
    'A mistake is a crown that shares a row, column or region with another '
        'crown, or touches one. It is marked and counted once, only if that is '
        'still so about 1 second later or when you move to another cell. A '
        'crown that only differs from the solution is neither marked nor '
        'counted.',
    'Hint explains the next crown logic can find; Fill it in then places it '
        'and locks the cell. A hint counts when it is shown.',
    'Undo takes back your last change. Restart clears your crowns and notes '
        'and keeps hinted cells. Neither lowers your time, mistakes or hints.',
  ];

  @override
  Widget example(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final brightness = colors.brightness;
    const side = 30.0;
    Widget cell(int row, int column) {
      final centre = row == 1 && column == 1;
      return Container(
        width: side,
        height: side,
        decoration: BoxDecoration(
          color: regionFill(brightness, 0),
          border: Border.all(color: boardLine(colors, heavy: false)),
        ),
        padding: const EdgeInsets.all(5),
        child: centre
            ? _crown(regionInk(brightness), false)
            : _autoCross(regionMuted(brightness)),
      );
    }

    return Semantics(
      label:
          'Example: a crown in the middle of a 3 by 3 block. Every cell around '
          'it is crossed out, because crowns may not touch.',
      excludeSemantics: true,
      child: Column(
        children: [
          const Text(
            'Where can the next crown not go?',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var row = 0; row < 3; row++)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var column = 0; column < 3; column++)
                      cell(row, column),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'A crown rules out its row, column, region and the cells around it.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  static final _autoCrossHelper = PlayHelper(
    'auto_cross',
    (_) => 'Cross out cells a crown rules out',
    (_) =>
        'Shows a quiet cross in the empty cells that share a row, column or '
        'region with a crown you placed, or touch it. It only follows your '
        'own crowns, never the solution, and is not a note or a mistake.',
  );

  @override
  bool get hostsGameActions => true;

  @override
  List<PlayHelper> get helpers => [_autoCrossHelper];

  GridStyle _style(GridRules rules) {
    final regions = (rules as CrownsRules).regions;
    return GridStyle(
      size: sqrt(regions.length).round(),
      symbols: const ['Crown'],
      boxRows: sqrt(regions.length).round(),
      boxColumns: sqrt(regions.length).round(),
      keysPerRow: 2,
      regions: regions,
      glyphs: _glyphs,
      spoken: SpokenMarks(
        value: (l10n) => l10n.crownValue,
        enter: (l10n) => l10n.crownEnter,
        note: (l10n) => l10n.crownNote,
        markNote: (l10n) => l10n.crownMarkNote,
      ),
    );
  }

  @override
  Widget board(
    PuzzleRules<GridMove> rules,
    ValueChanged<GridMove> onMove,
    bool Function(PlayHelper helper) isOn,
  ) => GridBoard(
    rules: rules as GridRules,
    style: _style(rules),
    onMove: onMove,
    tapCycles: true,
    swipeCrosses: true,
    helpers: GridHelpers(autoCross: isOn(_autoCrossHelper)),
  );

  @override
  Widget readOnlyBoard(PuzzleRules<GridMove> rules) => GridBoard(
    rules: rules as GridRules,
    style: _style(rules),
    onMove: (_) {},
    readOnly: true,
  );
}
