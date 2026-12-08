import 'package:flutter/material.dart';

import '../data/game_session.dart';
import 'format.dart';

/// The player's first result among the simulated rivals, by moves, then time.
class Scoreboard extends StatelessWidget {
  const Scoreboard({super.key, required this.session});

  final GameSession session;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final result = session.result!;
    final rows =
        [
          (name: 'You', you: true, moves: result.moves, ms: result.elapsedMs),
          for (final rival in session.daily.rivals())
            (
              name: rival.name,
              you: false,
              moves: rival.moves,
              ms: rival.timeMs,
            ),
        ]..sort(
          (a, b) => a.moves != b.moves
              ? a.moves.compareTo(b.moves)
              : a.ms.compareTo(b.ms),
        );
    final replayed =
        session.moves != result.moves || session.elapsedMs != result.elapsedMs;
    return Column(
      children: [
        Text('Solved!', style: text.headlineSmall),
        Text('Fewest possible moves: ${session.daily.puzzle.optimum}'),
        if (replayed)
          Text(
            'This replay: ${session.moves} moves in '
            '${duration(session.elapsedMs)}. Your first result counts.',
            textAlign: TextAlign.center,
          ),
        const SizedBox(height: 16),
        Text('Scoreboard', style: text.titleLarge),
        const Text(
          'Rivals are simulated by the app, not real people.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        for (final (index, row) in rows.indexed)
          ListTile(
            tileColor: row.you ? colors.secondaryContainer : null,
            leading: Text('${index + 1}', style: text.titleMedium),
            title: Text(row.name),
            subtitle: Text(row.you ? 'Your first solve' : 'Simulated rival'),
            trailing: Text('${row.moves} moves, ${duration(row.ms)}'),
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
