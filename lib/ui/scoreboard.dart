import 'package:flutter/material.dart';

import '../core/puzzle.dart';
import '../data/game_session.dart';
import 'format.dart';

/// The player's first result among the simulated rivals, in the puzzle's order.
class Scoreboard extends StatelessWidget {
  const Scoreboard({super.key, required this.session});

  final GameSession<Object?, Object?> session;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final result = session.result!;
    final kind = session.daily.kind;
    final ranking = kind.ranking;
    final you = RivalResult(
      name: 'You',
      moves: result.moves,
      timeMs: result.elapsedMs,
      mistakes: result.mistakes ?? 0,
      hints: result.hints ?? 0,
    );
    final rows = [you, ...session.daily.rivals()]..sort(ranking.compare);
    final replayed =
        session.moves != result.moves || session.elapsedMs != result.elapsedMs;
    final optimum = kind.optimumLine(session.daily.puzzle);
    final replay = switch (ranking) {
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
        Text('Solved!', style: text.headlineSmall),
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
            trailing: Text(resultStats(ranking, row), textAlign: TextAlign.end),
          ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          icon: const Icon(Icons.replay),
          label: const Text('Play again'),
          onPressed: session.replay,
        ),
      ],
    );
  }
}
