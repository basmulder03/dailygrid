import 'dart:async';

import 'package:flutter/material.dart';

import '../core/lights_out.dart';
import '../core/registry.dart';
import '../data/app_model.dart';
import '../data/game_session.dart';
import 'format.dart';
import 'scoreboard.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.model, required this.daily});

  final AppModel model;
  final DailyPuzzle daily;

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
        title: Text('Lights Out, ${difficultyName(daily.difficulty)}'),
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
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          Text('Time ${duration(_session.elapsedMs)}', style: text.titleMedium),
          Text('Moves ${_session.moves}', style: text.titleMedium),
        ],
      ),
      const SizedBox(height: 12),
      GridView.count(
        crossAxisCount: lightsOutSize,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          for (var cell = 0; cell < lightsOutCells; cell++)
            _Light(
              cell: cell,
              on: _session.board & (1 << cell) != 0,
              onTap: () => _session.press(cell),
            ),
        ],
      ),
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

class _Light extends StatelessWidget {
  const _Light({required this.cell, required this.on, required this.onTap});

  final int cell;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      container: true,
      button: true,
      label:
          'Row ${cell ~/ lightsOutSize + 1}, '
          'column ${cell % lightsOutSize + 1}, light ${on ? 'on' : 'off'}',
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: on ? colors.primary : colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          key: ValueKey('cell-$cell'),
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          // The icon tells on from off without relying on colour.
          child: Icon(
            on ? Icons.lightbulb : Icons.circle_outlined,
            color: on ? colors.onPrimary : colors.outline,
          ),
        ),
      ),
    );
  }
}
