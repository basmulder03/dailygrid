import 'package:flutter/material.dart';

import '../core/lights_out.dart';
import '../core/lights_out_kind.dart';
import '../core/puzzle.dart';
import '../l10n/gen/app_localizations.dart';
import 'accents.dart';
import 'board_colors.dart';
import 'board_labels.dart';
import 'game_actions.dart';
import 'hint_panel.dart';
import 'play_helper.dart';
import 'puzzle_view.dart';

class LightsOutView extends PuzzleView<LightsOutPuzzle, int> {
  const LightsOutView();

  @override
  PuzzleKind<LightsOutPuzzle, int> get kind => lightsOutKind;

  @override
  String get icon => 'lights_out';

  @override
  PuzzleAccent get accent => PuzzleAccent.lightsOut;

  @override
  List<String> get howTo => const [
    'Lights Out is a square of 25 lights. Some are on, some are off.',
    'Tap a light to flip it together with the lights directly above, below, '
        'left and right of it: on turns off, and off turns on. Diagonal '
        'lights do not change. At an edge there are fewer neighbours.',
    'Goal: turn every light off.',
    'Undo takes back your last tap and counts as a move. Restart brings back '
        'the starting board; time and moves carry on.',
    'Hint marks a light that is part of a shortest way to finish. Each hint '
        'shown adds 2 moves, whether you fill it in or close it.',
  ];

  @override
  bool get hostsGameActions => true;

  @override
  Widget example(BuildContext context) {
    // A 3 by 3 piece of a board, before and after tapping the middle.
    const before = {0, 1, 3, 4};
    const after = {0, 5, 7};
    return Semantics(
      label:
          'Example: tapping the middle light flips it and its four '
          'neighbours. The lit corner is diagonal, so it stays on.',
      excludeSemantics: true,
      child: const Column(
        children: [
          Text('Tap the middle light', textAlign: TextAlign.center),
          SizedBox(height: 8),
          _Example(lit: before, tapped: 4),
          Icon(Icons.arrow_downward),
          _Example(lit: after),
          SizedBox(height: 8),
          Text(
            'Five lights flipped. The corner stayed on.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  @override
  Widget board(
    PuzzleRules<int> rules,
    ValueChanged<int> onMove,
    bool Function(PlayHelper helper) isOn,
  ) {
    final lit = (rules as LightsOutRules).board;
    return Builder(
      builder: (context) {
        final game = GameActions.maybeOf(context)!;
        final open = game.openHint;
        return Column(
          children: [
            _grid(lit, onMove, open?.cell),
            const SizedBox(height: 8),
            // The panel covers the actions, so nothing above it moves.
            SizedBox(
              height: 176,
              child: open == null
                  ? Align(
                      alignment: Alignment.topCenter,
                      child: ActionRow(
                        children: [
                          IconButton.outlined(
                            tooltip: AppLocalizations.of(context).hintTooltip,
                            icon: const Icon(Icons.lightbulb_outline),
                            onPressed: game.onHint,
                          ),
                        ],
                      ),
                    )
                  : HintPanel(
                      hint: open,
                      onFill: game.onFillHint!,
                      onClose: game.onCloseHint!,
                    ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget readOnlyBoard(PuzzleRules<int> rules) =>
      _grid((rules as LightsOutRules).board, (_) {}, null);

  Widget _grid(int lit, ValueChanged<int> onMove, int? target) {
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
            target: cell == target,
            onTap: () => onMove(cell),
          ),
      ],
    );
  }
}

class _Light extends StatelessWidget {
  const _Light({
    required this.cell,
    required this.on,
    required this.target,
    required this.onTap,
  });

  final int cell;
  final bool on;

  /// The light an open hint is about.
  final bool target;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      container: true,
      button: true,
      label: spokenList(l10n, [
        l10n.cellPosition(cell ~/ lightsOutSize + 1, cell % lightsOutSize + 1),
        l10n.lightState(on ? 'on' : 'off'),
        if (target) l10n.cellHintTarget,
      ]),
      onTap: onTap,
      excludeSemantics: true,
      child: Container(
        // A gap, so the ring is seen against the page, not an unlit fill.
        padding: EdgeInsets.all(target ? 5 : 0),
        foregroundDecoration: target ? _ring(context) : null,
        child: _Face(on: on, inkKey: ValueKey('cell-$cell'), onTap: onTap),
      ),
    );
  }
}

/// The ring that marks a light to tap.
BoxDecoration _ring(BuildContext context) => BoxDecoration(
  border: Border.all(color: Theme.of(context).colorScheme.tertiary, width: 3),
  borderRadius: BorderRadius.circular(14),
);

/// How one light looks.
class _Face extends StatelessWidget {
  const _Face({required this.on, this.inkKey, this.onTap});

  final bool on;
  final Key? inkKey;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final look = lightLook(colors, on: on);
    return Material(
      color: look.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colors.outline, width: 1.5),
      ),
      child: InkWell(
        key: inkKey,
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        // The icon tells on from off without relying on colour.
        child: Icon(
          on ? Icons.lightbulb : Icons.circle_outlined,
          color: look.foreground,
        ),
      ),
    );
  }
}

class _Example extends StatelessWidget {
  const _Example({required this.lit, this.tapped});

  final Set<int> lit;
  final int? tapped;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var row = 0; row < 3; row++)
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var cell = row * 3; cell < row * 3 + 3; cell++)
              Container(
                width: 44,
                height: 44,
                padding: EdgeInsets.all(cell == tapped ? 5 : 2),
                // A ring marks the light to tap.
                foregroundDecoration: cell == tapped ? _ring(context) : null,
                child: _Face(on: lit.contains(cell)),
              ),
          ],
        ),
    ],
  );
}
