import 'package:flutter/material.dart';

import '../core/puzzle.dart';
import '../core/registry.dart';
import '../data/app_model.dart';
import 'calendar.dart';
import 'format.dart';
import 'game_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.model});

  final AppModel model;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Dailygrid')),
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
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text('Today', style: text.labelLarge),
                  Text(longDate(model.today), style: text.headlineSmall),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.local_fire_department),
                      const SizedBox(width: 8),
                      Text('Streak: $streak ${streak == 1 ? 'day' : 'days'}'),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (model.launched) ...[
                    _LightsOutCard(model: model),
                    const SizedBox(height: 16),
                    PuzzleCalendar(model: model),
                  ] else
                    Text(
                      'The first puzzles arrive on ${longDate(launchDate)}.',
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

class _LightsOutCard extends StatelessWidget {
  const _LightsOutCard({required this.model});

  final AppModel model;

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
            Text('Lights Out', style: text.titleLarge),
            Text(longDate(date), style: text.bodyMedium),
            const SizedBox(height: 4),
            const Text('Turn every light off.'),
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
    final solved = model.result(model.selected, difficulty) != null;
    final name = difficultyName(difficulty);
    return FilledButton.tonalIcon(
      key: ValueKey('difficulty-${difficulty.name}'),
      icon: Icon(solved ? Icons.check_circle : Icons.play_arrow),
      label: Text(solved ? '$name, solved' : name),
      onPressed: () {
        final daily = DailyPuzzle(model.selected, difficulty);
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => GameScreen(model: model, daily: daily),
          ),
        );
      },
    );
  }
}
