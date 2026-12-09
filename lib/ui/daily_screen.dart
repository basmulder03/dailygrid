import 'package:flutter/material.dart';

import '../core/calendar_date.dart';
import '../core/puzzle.dart';
import '../core/registry.dart';
import '../data/app_model.dart';
import 'format.dart';
import 'game_screen.dart';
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

  void _load() {
    widget.model.dailies
        .load(widget.view.kind, widget.date, widget.difficulty)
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
      return GameScreen(model: widget.model, view: widget.view, daily: daily);
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${widget.view.kind.title}, ${difficultyName(widget.difficulty)}',
        ),
      ),
      body: Center(
        child: _failed
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('This puzzle could not be made.'),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () {
                      setState(() => _failed = false);
                      _load();
                    },
                    child: const Text('Try again'),
                  ),
                ],
              )
            : const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Making the puzzle...'),
                ],
              ),
      ),
    );
  }
}
