import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/placement.dart';
import '../core/puzzle.dart';
import '../core/registry.dart';
import '../data/app_model.dart';
import '../data/game_session.dart';
import '../data/progress_store.dart';
import '../l10n/gen/app_localizations.dart';
import 'cast_avatar.dart';
import 'celebration.dart';
import 'format.dart';
import 'puzzle_names.dart';
import 'share_text.dart';

const _shareChannel = MethodChannel('io.github.basmulder03.dailygrid/share');

/// Opens the system share sheet with [text]; where there is none, copies it.
Future<void> _share(BuildContext context, String text) async {
  final messenger = ScaffoldMessenger.of(context);
  final l10n = AppLocalizations.of(context);
  if (defaultTargetPlatform == TargetPlatform.android) {
    try {
      await _shareChannel.invokeMethod<void>('share', text);
      return;
    } on MissingPluginException {
      // Copied below.
    } on PlatformException {
      // Copied below.
    }
  }
  await Clipboard.setData(ClipboardData(text: text));
  messenger.showSnackBar(SnackBar(content: Text(l10n.resultCopied)));
}

/// The player's first result among the simulated rivals, in the puzzle's order.
/// With a [session] it also tells of a replay and offers another one; without,
/// it only shows what was stored.
class Scoreboard extends StatelessWidget {
  const Scoreboard({
    super.key,
    required this.model,
    required this.daily,
    required this.result,
    this.session,
    this.celebrate = false,
  });

  final AppModel model;
  final Daily<Object?, Object?> daily;
  final SolveResult result;
  final GameSession<Object?, Object?>? session;

  /// Whether the puzzle was solved just now, on this screen.
  final bool celebrate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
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
    final rivals = model.rivalsFor(daily, result.cast);
    final rows = [you, ...rivals]..sort(ranking.compare);
    final place = placement(rows, you, ranking);
    final ahead = place.ahead;
    // Only for the solve just recorded: not on a replay or when reopened.
    final best =
        (session?.firstSolve ?? false) && model.isPersonalBest(daily, result);
    final replayed =
        session != null &&
        (session.moves != result.moves ||
            session.elapsedMs != result.elapsedMs);
    final optimum = optimumLine(l10n, kind, daily.puzzle);
    final replay = session == null
        ? ''
        : switch (ranking) {
            Ranking.movesThenTime => l10n.replayMoves(
              session.moves,
              duration(l10n, session.elapsedMs),
            ),
            Ranking.timeWithPenalties => l10n.replayTimed(
              resultStats(
                l10n,
                ranking,
                RivalResult(
                  name: 'You',
                  moves: session.moves,
                  timeMs: session.elapsedMs,
                  mistakes: session.mistakes,
                  hints: session.hints,
                ),
                inline: true,
              ),
            ),
          };
    return Column(
      children: [
        if (session != null)
          Celebration(
            play: celebrate,
            child: Text(l10n.solved, style: text.headlineSmall),
          ),
        if (optimum != null) Text(optimum),
        if (replayed) Text(replay, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        _Stars(place.stars),
        Text(l10n.youBeat(place.beaten, place.of), textAlign: TextAlign.center),
        if (ahead != null)
          Text(l10n.rivalAhead(ahead), textAlign: TextAlign.center),
        if (best)
          Text(
            l10n.personalBest,
            style: text.titleMedium,
            textAlign: TextAlign.center,
          ),
        const SizedBox(height: 16),
        Text(l10n.scoreboard, style: text.titleLarge),
        Text(l10n.rivalsSimulated, textAlign: TextAlign.center),
        if (ranking == Ranking.timeWithPenalties)
          Text(
            l10n.rankedByTime(
              Ranking.mistakePenaltyMs ~/ 1000,
              Ranking.hintPenaltyMs ~/ 1000,
            ),
            textAlign: TextAlign.center,
          ),
        const SizedBox(height: 8),
        for (final (index, row) in rows.indexed)
          ListTile(
            tileColor: identical(row, you) ? colors.secondaryContainer : null,
            leading: result.cast == null || identical(row, you)
                ? Text('${index + 1}', style: text.titleMedium)
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('${index + 1}', style: text.titleMedium),
                      const SizedBox(width: 8),
                      // The cast comes in slot order.
                      CastAvatar(slot: rivals.indexOf(row), name: row.name),
                    ],
                  ),
            title: Text(identical(row, you) ? l10n.you : row.name),
            subtitle: Text(
              identical(row, you) ? l10n.yourFirstSolve : l10n.simulatedRival,
            ),
            // Capped, so that large text wraps instead of filling the tile.
            trailing: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 130),
              child: Text(
                resultStats(l10n, ranking, row),
                textAlign: TextAlign.end,
              ),
            ),
          ),
        const SizedBox(height: 16),
        FilledButton.tonalIcon(
          icon: const Icon(Icons.share),
          label: Text(l10n.share),
          onPressed: () => _share(
            context,
            shareText(
              l10n: l10n,
              title: puzzleName(l10n, kind),
              date: daily.date,
              difficulty: daily.difficulty,
              result: result,
            ),
          ),
        ),
        if (session != null)
          OutlinedButton.icon(
            icon: const Icon(Icons.replay),
            label: Text(l10n.playAgain),
            onPressed: session.replay,
          ),
      ],
    );
  }
}

class _Stars extends StatelessWidget {
  const _Stars(this.stars);

  final int stars;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Semantics(
      container: true,
      label: AppLocalizations.of(context).starsLabel(stars, 3),
      child: ExcludeSemantics(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < 3; i++)
              Icon(
                i < stars ? Icons.star : Icons.star_border,
                size: 40,
                color: color,
              ),
          ],
        ),
      ),
    );
  }
}
