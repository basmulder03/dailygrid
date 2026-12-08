import 'dart:async';

import 'package:flutter/material.dart';

import '../core/registry.dart';
import '../data/app_model.dart';
import '../data/game_session.dart';
import 'format.dart';
import 'puzzle_view.dart';
import 'scoreboard.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.model,
    required this.view,
    required this.daily,
  });

  final AppModel model;
  final PuzzleView<Object?, Object?> view;
  final Daily<Object?, Object?> daily;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with WidgetsBindingObserver {
  late final GameSession _session = GameSession(widget.model, widget.daily);
  late final Timer _tick;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _session.resume();
    _tick = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (!_session.solved) setState(() {});
    });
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
    return Scaffold(
      appBar: AppBar(
        title: Text('${daily.kind.title}, ${difficultyName(daily.difficulty)}'),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _session,
          builder: (context, _) => SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  children: [
                    Text(longDate(daily.date)),
                    const SizedBox(height: 12),
                    if (_session.solved)
                      Scoreboard(session: _session)
                    else
                      ..._playing(context),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _playing(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return [
      SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceEvenly,
          spacing: 16,
          children: [
            Text(
              'Time ${duration(_session.elapsedMs)}',
              style: text.titleMedium,
            ),
            for (final stat in playingStats(
              widget.daily.kind.ranking,
              moves: _session.moves,
              mistakes: _session.mistakes,
              hints: _session.hints,
            ))
              Text(stat, style: text.titleMedium),
          ],
        ),
      ),
      const SizedBox(height: 12),
      widget.view.board(_session.rules, _session.press),
      const SizedBox(height: 16),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          OutlinedButton.icon(
            icon: const Icon(Icons.undo),
            label: const Text('Undo'),
            onPressed: _session.canUndo ? _session.undo : null,
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.restart_alt),
            label: const Text('Restart'),
            onPressed: _session.restart,
          ),
        ],
      ),
    ];
  }
}
