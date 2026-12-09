import 'package:flutter/material.dart';

import '../core/puzzle.dart';
import '../core/registry.dart';
import '../data/app_model.dart';
import 'daily_screen.dart';
import 'date_strip.dart';
import 'format.dart';
import 'puzzle_view.dart';
import 'settings_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.model, required this.puzzles});

  final AppModel model;
  final List<PuzzleView<Object?, Object?>> puzzles;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Dailygrid'),
      actions: [
        IconButton(
          tooltip: 'Settings',
          icon: const Icon(Icons.settings),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => SettingsScreen(model: model, puzzles: puzzles),
            ),
          ),
        ),
      ],
    ),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: model,
        builder: (context, _) {
          final text = Theme.of(context).textTheme;
          final streak = model.streak;
          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                children: [
                  if (model.launched) DateStrip(model: model, puzzles: puzzles),
                  Expanded(
                    child: ListView(
                      key: const ValueKey('home-list'),
                      padding: const EdgeInsets.all(16),
                      children: [
                        Text('Today', style: text.labelLarge),
                        Text(longDate(model.today), style: text.headlineSmall),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(Icons.local_fire_department),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'Streak: $streak '
                                '${streak == 1 ? 'day' : 'days'}',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        if (model.launched)
                          for (final view in puzzles) ...[
                            _PuzzleCard(model: model, view: view),
                            const SizedBox(height: 16),
                          ]
                        else
                          Text(
                            'The first puzzles arrive on '
                            '${longDate(launchDate)}.',
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
}

class _PuzzleCard extends StatelessWidget {
  const _PuzzleCard({required this.model, required this.view});

  final AppModel model;
  final PuzzleView<Object?, Object?> view;

  @override
  Widget build(BuildContext context) {
    final date = model.selected;
    final text = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(view.kind.title, style: text.titleLarge),
            Text(longDate(date), style: text.bodyMedium),
            const SizedBox(height: 4),
            Text(view.kind.goal),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final difficulty in Difficulty.values)
                  _button(context, difficulty),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _button(BuildContext context, Difficulty difficulty) {
    final solved =
        model.result(model.selected, difficulty, kind: view.kind) != null;
    final name = difficultyName(difficulty);
    final lock = model.lockReason(view.kind, model.selected, difficulty);
    if (lock != null) {
      return FilledButton.tonalIcon(
        key: ValueKey('difficulty-${difficulty.name}'),
        icon: const Icon(Icons.lock),
        label: Text('$name, ${lock.message}'),
        onPressed: null,
      );
    }
    return FilledButton.tonalIcon(
      key: ValueKey('difficulty-${difficulty.name}'),
      icon: Icon(solved ? Icons.check_circle : Icons.play_arrow),
      label: Text(solved ? '$name, solved' : name),
      onPressed: () {
        final date = model.selected;
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => DailyScreen(
              model: model,
              view: view,
              date: date,
              difficulty: difficulty,
            ),
          ),
        );
      },
    );
  }
}
