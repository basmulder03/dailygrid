import 'package:flutter/material.dart';

import '../core/calendar_date.dart';
import '../core/puzzle.dart';
import '../core/registry.dart';
import '../data/app_model.dart';
import '../data/progress_store.dart';
import '../l10n/gen/app_localizations.dart';
import 'format.dart';
import 'game_screen.dart';
import 'puzzle_names.dart';
import 'solved_screen.dart';
import 'puzzle_view.dart';

/// The game of one day, after a loading state if its puzzle is not made yet.
class DailyScreen extends StatefulWidget {
  const DailyScreen({
    super.key,
    required this.model,
    required this.view,
    required this.date,
    required this.difficulty,
  });

  final AppModel model;
  final PuzzleView<Object?, Object?> view;
  final CalendarDate date;
  final Difficulty difficulty;

  @override
  State<DailyScreen> createState() => _DailyScreenState();
}

class _DailyScreenState extends State<DailyScreen> {
  Daily<Object?, Object?>? _daily;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    widget.model.opened(widget.view.kind, widget.difficulty);
    _daily = widget.model.dailies.ready(
      widget.view.kind,
      widget.date,
      widget.difficulty,
    );
    if (_daily == null) _load();
  }

  /// Decided once, when opened: solving it now keeps the game on screen.
  late final SolveResult? _result = widget.model.result(
    widget.date,
    widget.difficulty,
    kind: widget.view.kind,
  );

  void _load() {
    widget.model.dailies
        .load(
          widget.view.kind,
          widget.date,
          widget.difficulty,
          // A solved puzzle opens read-only and must leave no trace.
          store: _result == null,
        )
        .then(
          (daily) {
            if (mounted) setState(() => _daily = daily);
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
    final daily = _daily;
    if (daily != null) {
      final result = _result;
      if (result != null) {
        return SolvedScreen(
          model: widget.model,
          view: widget.view,
          daily: daily,
          result: result,
        );
      }
      return GameScreen(model: widget.model, view: widget.view, daily: daily);
    }
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          l10n.puzzleTitle(
            puzzleName(l10n, widget.view.kind),
            difficultyName(l10n, widget.difficulty),
          ),
        ),
      ),
      body: Center(
        child: _failed
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(l10n.puzzleFailed),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () {
                      setState(() => _failed = false);
                      _load();
                    },
                    child: Text(l10n.tryAgain),
                  ),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(l10n.makingPuzzle),
                ],
              ),
      ),
    );
  }
}
