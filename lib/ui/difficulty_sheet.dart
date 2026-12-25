import 'package:flutter/material.dart';

import '../core/puzzle.dart';
import '../data/app_model.dart';
import '../l10n/gen/app_localizations.dart';
import 'daily_screen.dart';
import 'format.dart';
import 'puzzle_names.dart';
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
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(puzzleName(l10n, view.kind), style: text.titleLarge),
              Text(longDate(l10n, date), style: text.bodyMedium),
              const SizedBox(height: 4),
              Text(puzzleGoal(l10n, view.kind)),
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
    final l10n = AppLocalizations.of(context);
    final name = difficultyName(l10n, difficulty);
    final lock = model.lockReason(view.kind, date, difficulty);
    if (lock != null) {
      return FilledButton.tonalIcon(
        key: ValueKey('difficulty-${difficulty.name}'),
        icon: const Icon(Icons.lock),
        label: Text(l10n.difficultyLocked(name, lockMessage(l10n, lock))),
        onPressed: null,
      );
    }
    return FilledButton.tonalIcon(
      key: ValueKey('difficulty-${difficulty.name}'),
      icon: Icon(solved ? Icons.check_circle : Icons.play_arrow),
      label: Text(
        solved
            ? l10n.difficultySolved(name)
            : saved
            ? l10n.difficultyContinue(name)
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
