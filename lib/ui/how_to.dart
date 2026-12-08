import 'package:flutter/material.dart';

import '../core/puzzle.dart';
import 'puzzle_view.dart';

/// Rules, goal and an example of [view]'s puzzle. Completes when closed.
Future<void> showHowTo(
  BuildContext context,
  PuzzleView<Object?, Object?> view,
) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    scrollable: true,
    title: Text('How to play ${view.kind.title}'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final paragraph in view.howTo) ...[
          Text(paragraph),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 8),
        view.example(context),
        const SizedBox(height: 16),
        Text(_scoring(view.kind.ranking)),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Got it'),
      ),
    ],
  ),
);

String _scoring(Ranking ranking) {
  final order = switch (ranking) {
    Ranking.movesThenTime => 'fewer moves first, then less time',
    Ranking.timeWithPenalties =>
      'by time, plus ${Ranking.mistakePenaltyMs ~/ 1000} s per mistake and '
          '${Ranking.hintPenaltyMs ~/ 1000} s per hint',
  };
  return 'Your first solve is the one that counts. The scoreboard ranks $order.';
}
