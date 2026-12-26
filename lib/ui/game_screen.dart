import 'dart:async';

import 'package:flutter/material.dart';

import '../core/registry.dart';
import '../data/app_model.dart';
import '../data/game_session.dart';
import '../l10n/gen/app_localizations.dart';
import 'accents.dart';
import 'format.dart';
import 'game_actions.dart';
import 'how_to.dart';
import 'puzzle_names.dart';
import 'puzzle_settings.dart';
import 'puzzle_view.dart';
import 'scoreboard.dart';

/// A day's puzzle, or with no [daily] what [session], [title] and [solved] say.
class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.model,
    required this.view,
    this.daily,
    this.session,
    this.title,
    this.solved,
  });

  final AppModel model;
  final PuzzleView<Object?, Object?> view;
  final Daily<Object?, Object?>? daily;

  final GameSession<Object?, Object?> Function()? session;
  final String? title;
  final Widget Function(GameSession<Object?, Object?>, bool celebrate)? solved;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with WidgetsBindingObserver {
  late final GameSession<Object?, Object?> _session =
      widget.session?.call() ?? GameSession(widget.model, widget.daily!);
  late final Timer _tick;
  bool _howToOpen = false;

  /// Set once the board is seen unsolved, so that a solve here is celebrated.
  bool _celebrate = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.model.store.howToSeen(widget.view.kind)) {
      _session.resume();
    } else {
      // Held from the start, so the clock never runs before the rules show.
      _session.hold();
      WidgetsBinding.instance.addPostFrameCallback((_) => _showHowTo());
    }
    _tick = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (!_session.solved) setState(() {});
    });
  }

  Future<void> _showHowTo() async {
    if (!mounted || _howToOpen) return;
    _howToOpen = true;
    _session.hold();
    widget.model.store.markHowToSeen(widget.view.kind);
    await showHowTo(context, widget.view);
    _howToOpen = false;
    if (mounted) _session.release();
  }

  Future<void> _showSettings() async {
    if (!mounted) return;
    _session.hold();
    await showPuzzleSettings(context, widget.model, widget.view);
    if (mounted) _session.release();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _session.resume();
      case AppLifecycleState.inactive:
        // The board can still be visible (split screen): save, keep timing.
        _session.pause();
        _session.resume();
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        _session.pause();
    }
  }

  @override
  void dispose() {
    _tick.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _session.pause();
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final daily = widget.daily;
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.title ??
              l10n.puzzleTitle(
                puzzleName(l10n, daily!.kind),
                difficultyName(l10n, daily.difficulty),
              ),
        ),
        actions: [
          IconButton(
            tooltip: l10n.howToPlay,
            icon: const Icon(Icons.help_outline),
            onPressed: _showHowTo,
          ),
        ],
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([_session, widget.model]),
          builder: (context, _) {
            if (!_session.solved) _celebrate = true;
            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    children: [
                      if (daily != null) Text(longDate(l10n, daily.date)),
                      const SizedBox(height: 12),
                      if (_session.solved)
                        widget.solved?.call(_session, _celebrate) ??
                            Scoreboard(
                              model: widget.model,
                              daily: daily!,
                              result: _session.result!,
                              session: _session,
                              celebrate: _celebrate,
                            )
                      else
                        ..._playing(context),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  List<Widget> _playing(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return [
      SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceEvenly,
          spacing: 16,
          children: [
            Text(
              l10n.statTime(duration(l10n, _session.elapsedMs)),
              style: text.titleMedium,
            ),
            for (final stat in playingStats(
              l10n,
              _session.slot.kind.ranking,
              moves: _session.moves,
              mistakes: _session.mistakes,
              hints: _session.hints,
            ))
              Text(stat, style: text.titleMedium),
          ],
        ),
      ),
      const SizedBox(height: 12),
      BoardCard(
        accent: widget.view.accent,
        child: GameActions(
          canUndo: _session.canUndo,
          onUndo: _session.undo,
          onRestart: _session.restart,
          onSettings: widget.view.helpers.isNotEmpty ? _showSettings : null,
          onSelect: _session.moveTo,
          openHint: _session.openHint,
          onHint: _session.slot.kind.explainsHints ? _session.showHint : null,
          onFillHint: _session.fillHint,
          onCloseHint: _session.closeHint,
          child: widget.view.board(
            _session.rules,
            _session.press,
            (helper) => widget.model.helperOn(
              widget.view.kind,
              helper.id,
              defaultOn: helper.defaultOn,
            ),
          ),
        ),
      ),
      if (!widget.view.hostsGameActions) ...[
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            IconButton.outlined(
              tooltip: l10n.undo,
              icon: const Icon(Icons.undo),
              onPressed: _session.canUndo ? _session.undo : null,
            ),
            IconButton.outlined(
              tooltip: l10n.restart,
              icon: const Icon(Icons.restart_alt),
              onPressed: _session.restart,
            ),
            if (widget.view.helpers.isNotEmpty)
              IconButton.outlined(
                tooltip: l10n.puzzleSettings,
                icon: const Icon(Icons.tune),
                onPressed: _showSettings,
              ),
          ],
        ),
      ],
    ];
  }
}
