import 'package:flutter/material.dart';

import '../core/puzzle.dart';
import '../data/app_model.dart';
import '../data/game_session.dart';
import '../data/infinite_loader.dart';
import '../l10n/gen/app_localizations.dart';
import 'celebration.dart';
import 'format.dart';
import 'game_screen.dart';
import 'puzzle_names.dart';
import 'puzzle_view.dart';
import 'puzzles.dart';

/// Endless puzzles of one kind, or of any with [surprise]: the kept one first.
class InfiniteGameScreen extends StatefulWidget {
  const InfiniteGameScreen({
    super.key,
    required this.model,
    required this.view,
    required this.loader,
    this.surprise = false,
  });

  final AppModel model;
  final PuzzleView<Object?, Object?> view;
  final InfiniteLoader loader;

  final bool surprise;

  @override
  State<InfiniteGameScreen> createState() => _InfiniteGameScreenState();
}

class _InfiniteGameScreenState extends State<InfiniteGameScreen> {
  AnyInfiniteSlot? _slot;
  bool _failed = false;

  /// Chosen on opening, so that its puzzle can be made ahead.
  late final PuzzleView<Object?, Object?> _next = widget.surprise
      ? (puzzleViews.where(_released).toList()..shuffle()).first
      : widget.view;

  bool _released(PuzzleView<Object?, Object?> view) =>
      !view.kind.unscheduled && !view.kind.withheldOn(widget.model.today);

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _retry() {
    setState(() => _failed = false);
    _load();
  }

  void _load() {
    final today = widget.model.today;
    widget.loader
        .open(widget.view.kind, today)
        .then(
          (slot) {
            if (!mounted) return;
            widget.loader.prefetch(_next.kind, today);
            setState(() => _slot = slot);
          },
          onError: (Object error, StackTrace stack) {
            FlutterError.reportError(
              FlutterErrorDetails(exception: error, stack: stack),
            );
            if (mounted) setState(() => _failed = true);
          },
        );
  }

  @override
  Widget build(BuildContext context) {
    final slot = _slot;
    final l10n = AppLocalizations.of(context);
    final name = puzzleName(l10n, widget.view.kind);
    if (slot == null) {
      return Scaffold(
        appBar: AppBar(title: Text(name)),
        body: Center(
          child: !_failed
              ? CircularProgressIndicator(semanticsLabel: l10n.makingPuzzle)
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(l10n.puzzleFailed),
                    FilledButton(onPressed: _retry, child: Text(l10n.tryAgain)),
                  ],
                ),
        ),
      );
    }
    return GameScreen(
      model: widget.model,
      view: widget.view,
      session: () => GameSession.withSlot(widget.model, slot),
      title: l10n.puzzleTitle(name, difficultyName(l10n, slot.difficulty)),
      solved: _solved,
    );
  }

  Widget _solved(GameSession<Object?, Object?> session, bool celebrate) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final result = session.result!;
    return Column(
      children: [
        Celebration(
          play: celebrate,
          child: Text(l10n.solved, style: text.headlineSmall),
        ),
        Text(
          resultStats(
            l10n,
            widget.view.kind.ranking,
            RivalResult(
              name: 'You',
              moves: result.moves,
              timeMs: result.elapsedMs,
              mistakes: result.mistakes ?? 0,
              hints: result.hints ?? 0,
            ),
            inline: true,
          ),
          style: text.titleMedium,
          textAlign: TextAlign.center,
        ),
        Text(l10n.infiniteSolved(widget.loader.store.solved)),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () => Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(
              builder: (_) => InfiniteGameScreen(
                model: widget.model,
                view: _next,
                loader: widget.loader,
                surprise: widget.surprise,
              ),
            ),
          ),
          child: Text(l10n.infiniteNext),
        ),
      ],
    );
  }
}
