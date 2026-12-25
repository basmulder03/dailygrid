import 'package:flutter/material.dart';

import '../core/puzzle.dart';
import '../data/app_model.dart';
import '../l10n/gen/app_localizations.dart';
import 'daily_screen.dart';
import 'format.dart';
import 'puzzle_view.dart';

/// Asks which difficulty of [view] to open on the selected day, then opens it.
Future<void> showDifficultySheet(
  BuildContext context, {
  required AppModel model,
  required PuzzleView<Object?, Object?> view,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => DifficultySheet(model: model, view: view),
);

class DifficultySheet extends StatelessWidget {
  const DifficultySheet({super.key, required this.model, required this.view});

  final AppModel model;
  final PuzzleView<Object?, Object?> view;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final date = model.selected;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(view.kind.title, style: text.titleLarge),
              Text(
                longDate(AppLocalizations.of(context), date),
                style: text.bodyMedium,
              ),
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
      ),
    );
  }

  Widget _button(BuildContext context, Difficulty difficulty) {
    final date = model.selected;
    final solved = model.result(date, difficulty, kind: view.kind) != null;
    final saved = model.store.hasSavedGame(date, difficulty, kind: view.kind);
    final name = difficultyName(AppLocalizations.of(context), difficulty);
    final lock = model.lockReason(view.kind, date, difficulty);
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
      label: Text(
        solved
            ? '$name, solved'
            : saved
            ? '$name, continue'
            : name,
      ),
      onPressed: () {
        final navigator = Navigator.of(context);
        navigator.pop();
        navigator.push(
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
