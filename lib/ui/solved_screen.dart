import 'package:flutter/material.dart';

import '../core/puzzle.dart';
import '../core/registry.dart';
import '../data/app_model.dart';
import '../data/progress_store.dart';
import '../data/solved_game.dart';
import '../l10n/gen/app_localizations.dart';
import 'accents.dart';
import 'format.dart';
import 'puzzle_names.dart';
import 'puzzle_view.dart';
import 'read_only_board.dart';
import 'scoreboard.dart';

/// A solved puzzle, for looking at: the finished board, the stored result and
/// the scoreboard as it was. It has no session, so it never writes anything.
class SolvedScreen extends StatelessWidget {
  const SolvedScreen({
    super.key,
    required this.model,
    required this.view,
    required this.daily,
    required this.result,
  });

  final AppModel model;
  final PuzzleView<Object?, Object?> view;
  final Daily<Object?, Object?> daily;
  final SolveResult result;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final ranking = daily.kind.ranking;
    final you = RivalResult(
      name: 'You',
      moves: result.moves,
      timeMs: result.elapsedMs,
      mistakes: result.mistakes ?? 0,
      hints: result.hints ?? 0,
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(
          l10n.puzzleTitle(
            puzzleName(l10n, daily.kind),
            difficultyName(l10n, daily.difficulty),
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                children: [
                  Text(longDate(l10n, daily.date)),
                  const SizedBox(height: 8),
                  Chip(
                    avatar: const Icon(Icons.lock_outline, size: 18),
                    label: Text(l10n.solvedReadOnly),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    resultStats(l10n, ranking, you, inline: true),
                    style: text.titleMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  BoardCard(
                    accent: view.accent,
                    child: ReadOnlyBoard(
                      child: view.readOnlyBoard(solvedRules(daily)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Scoreboard(model: model, daily: daily, result: result),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
