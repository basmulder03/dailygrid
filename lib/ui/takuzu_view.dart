import 'dart:math';

import 'package:flutter/material.dart';

import '../core/grid.dart';
import '../core/grid_rules.dart';
import '../core/puzzle.dart';
import '../core/takuzu.dart';
import '../core/takuzu_kind.dart';
import '../l10n/gen/app_localizations.dart';
import 'accents.dart';
import 'grid_board.dart';
import 'play_helper.dart';
import 'puzzle_view.dart';

class TakuzuView extends PuzzleView<TakuzuPuzzle, GridMove> {
  const TakuzuView();

  @override
  PuzzleKind<TakuzuPuzzle, GridMove> get kind => takuzuKind;

  @override
  String get icon => 'takuzu';

  @override
  PuzzleAccent get accent => PuzzleAccent.takuzu;

  @override
  List<String> howTo(AppLocalizations l10n) => [
    l10n.takuzuHowToBoard,
    l10n.takuzuHowToGoal,
    l10n.takuzuHowToTap,
    l10n.takuzuHowToMistake,
    l10n.gridHowToHint,
    l10n.gridHowToUndo,
  ];

  @override
  Widget example(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      label: l10n.takuzuExampleLabel,
      excludeSemantics: true,
      child: Column(
        children: [
          Text(l10n.takuzuExampleQuestion, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          const ExampleCells(['1', '0', '0', '', '', ''], marked: 3),
          const Icon(Icons.arrow_downward),
          const ExampleCells(['1', '0', '0', '1', '', ''], marked: 3),
          const SizedBox(height: 8),
          Text(l10n.takuzuExampleAnswer, textAlign: TextAlign.center),
        ],
      ),
    );
  }

  static final _peers = PlayHelper(
    'peers',
    (l10n) => l10n.takuzuPeersTitle,
    (l10n) => l10n.takuzuPeersDescription,
  );
  static final _counts = PlayHelper(
    'counts',
    (l10n) => l10n.takuzuCountsTitle,
    (l10n) => l10n.takuzuCountsDescription,
  );
  static final _complete = PlayHelper(
    'complete',
    (l10n) => l10n.takuzuCompleteTitle,
    (l10n) => l10n.takuzuCompleteDescription,
  );
  static final _triples = PlayHelper(
    'triples',
    (l10n) => l10n.takuzuTriplesTitle,
    (l10n) => l10n.takuzuTriplesDescription,
  );

  @override
  bool get hostsGameActions => true;

  @override
  List<PlayHelper> get helpers => [_peers, _counts, _complete, _triples];

  @override
  Widget board(
    PuzzleRules<GridMove> rules,
    ValueChanged<GridMove> onMove,
    bool Function(PlayHelper helper) isOn,
  ) {
    final grid = rules as GridRules;
    return GridBoard(
      rules: grid,
      style: _style(grid),
      onMove: onMove,
      tapCycles: true,
      helpers: GridHelpers(
        peers: isOn(_peers),
        counts: isOn(_counts),
        complete: isOn(_complete),
        triples: isOn(_triples),
      ),
    );
  }

  GridStyle _style(GridRules grid) {
    final size = sqrt(grid.givens.length).round();
    return GridStyle(
      size: size,
      symbols: const ['0', '1'],
      boxRows: size,
      boxColumns: size,
      keysPerRow: 3,
      reserveCounts: true,
    );
  }

  @override
  Widget readOnlyBoard(PuzzleRules<GridMove> rules) => GridBoard(
    rules: rules as GridRules,
    style: _style(rules),
    onMove: (_) {},
    readOnly: true,
  );
}
