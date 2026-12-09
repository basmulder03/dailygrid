import 'package:flutter/material.dart';

import '../core/puzzle.dart';
import '../core/registry.dart';
import '../data/game_session.dart';
import '../data/progress_store.dart';
import 'format.dart';

/// The player's first result among the simulated rivals, in the puzzle's order.
/// With a [session] it also tells of a replay and offers another one; without,
/// it only shows what was stored.
class Scoreboard extends StatelessWidget {
  const Scoreboard({
    super.key,
    required this.daily,
    required this.result,
    this.session,
  });

  final Daily<Object?, Object?> daily;
  final SolveResult result;
  final GameSession<Object?, Object?>? session;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final session = this.session;
    final kind = daily.kind;
    final ranking = kind.ranking;
    final you = RivalResult(
      name: 'You',
      moves: result.moves,
      timeMs: result.elapsedMs,
      mistakes: result.mistakes ?? 0,
      hints: result.hints ?? 0,
    );
    final rows = [you, ...daily.rivals()]..sort(ranking.compare);
    final replayed =
        session != null &&
        (session.moves != result.moves ||
            session.elapsedMs != result.elapsedMs);
    final optimum = kind.optimumLine(daily.puzzle);
    final replay = session == null
        ? ''
        : switch (ranking) {
            Ranking.movesThenTime =>
              '${session.moves} moves in ${duration(session.elapsedMs)}',
            Ranking.timeWithPenalties => resultStats(
              ranking,
              RivalResult(
                name: 'You',
                moves: session.moves,
                timeMs: session.elapsedMs,
                mistakes: session.mistakes,
                hints: session.hints,
              ),
            ).replaceFirst('\n', ', '),
          };
    return Column(
      children: [
        if (session != null) Text('Solved!', style: text.headlineSmall),
        if (optimum != null) Text(optimum),
        if (replayed)
          Text(
            'This replay: $replay. Your first result counts.',
            textAlign: TextAlign.center,
          ),
        const SizedBox(height: 16),
        Text('Scoreboard', style: text.titleLarge),
        const Text(
          'Rivals are simulated by the app, not real people.',
          textAlign: TextAlign.center,
        ),
        if (ranking == Ranking.timeWithPenalties)
          Text(
            'Ranked by time, plus '
            '${Ranking.mistakePenaltyMs ~/ 1000} s per mistake and '
            '${Ranking.hintPenaltyMs ~/ 1000} s per hint.',
            textAlign: TextAlign.center,
          ),
        const SizedBox(height: 8),
        for (final (index, row) in rows.indexed)
          ListTile(
            tileColor: identical(row, you) ? colors.secondaryContainer : null,
            leading: Text('${index + 1}', style: text.titleMedium),
            title: Text(row.name),
            subtitle: Text(
              identical(row, you) ? 'Your first solve' : 'Simulated rival',
            ),
            // Capped, so that large text wraps instead of filling the tile.
            trailing: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 130),
              child: Text(resultStats(ranking, row), textAlign: TextAlign.end),
            ),
          ),
        const SizedBox(height: 16),
        if (session != null)
          OutlinedButton.icon(
            icon: const Icon(Icons.replay),
            label: const Text('Play again'),
            onPressed: session.replay,
          ),
      ],
    );
  }
}
