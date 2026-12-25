import 'package:flutter/material.dart';

import '../core/puzzle.dart';
import '../l10n/gen/app_localizations.dart';
import 'puzzle_names.dart';
import 'puzzle_view.dart';

/// Rules, goal and an example of [view]'s puzzle. Completes when closed.
Future<void> showHowTo(
  BuildContext context,
  PuzzleView<Object?, Object?> view,
) => showDialog<void>(
  context: context,
  builder: (context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      scrollable: true,
      title: Text(l10n.howToPlayTitle(puzzleName(l10n, view.kind))),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final paragraph in view.howTo(l10n)) ...[
            Text(paragraph),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 8),
          view.example(context),
          const SizedBox(height: 16),
          Text(_scoring(l10n, view.kind.ranking)),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.gotIt),
        ),
      ],
    );
  },
);

String _scoring(AppLocalizations l10n, Ranking ranking) => switch (ranking) {
  Ranking.movesThenTime => l10n.howToScoringMoves,
  Ranking.timeWithPenalties => l10n.howToScoringTimed(
    Ranking.mistakePenaltyMs ~/ 1000,
    Ranking.hintPenaltyMs ~/ 1000,
  ),
};
