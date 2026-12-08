import 'package:flutter/foundation.dart';

import '../core/calendar_date.dart';
import '../core/lights_out.dart';
import '../core/registry.dart';
import 'app_model.dart';
import 'progress_store.dart';

/// One attempt at a daily puzzle.
class GameSession extends ChangeNotifier {
  GameSession(this.model, this.daily)
    : _board = daily.puzzle.board,
      _result = model.result(daily.date, daily.difficulty) {
    if (_result != null) {
      // Already solved: show the scoreboard, even if a replay is unfinished.
      _solved = true;
      _board = 0;
      _moves = _result!.moves;
      _baseMs = _result!.elapsedMs;
    } else {
      final saved = model.store.savedGame(daily.date, daily.difficulty);
      if (saved != null) _restore(saved);
    }
  }

  final AppModel model;
  final DailyPuzzle daily;

  final Stopwatch _watch = Stopwatch();
  final List<int> _history = [];
  int _board;
  int _moves = 0;
  int _baseMs = 0;
  bool _solved = false;
  SolveResult? _result;

  int get board => _board;
  int get moves => _moves;
  int get elapsedMs => _baseMs + _watch.elapsedMilliseconds;
  bool get solved => _solved;
  bool get canUndo => !_solved && _history.isNotEmpty;

  /// The first solve, which is the one that counts.
  SolveResult? get result => _result;

  void _restore(SavedGame saved) {
    _board = saved.board;
    _moves = saved.moves;
    _baseMs = saved.elapsedMs;
    _history.addAll(saved.history);
  }

  void resume() {
    if (!_solved) _watch.start();
  }

  /// Stops the timer and saves.
  void pause() {
    _watch.stop();
    _save();
  }

  void press(int cell) {
    if (_solved) return;
    _history.add(cell);
    _toggle(cell);
  }

  /// Takes back the last press. It counts as a move, like pressing it again.
  void undo() {
    if (!canUndo) return;
    _toggle(_history.removeLast());
  }

  /// Back to the starting board; time and moves carry on.
  void restart() {
    if (_solved) return;
    _board = daily.puzzle.board;
    _history.clear();
    _save();
    notifyListeners();
  }

  /// Another attempt at a solved puzzle, carrying on an unfinished one. The
  /// first result stays.
  void replay() {
    _solved = false;
    _board = daily.puzzle.board;
    _history.clear();
    _moves = 0;
    _baseMs = 0;
    final saved = model.store.savedGame(daily.date, daily.difficulty);
    if (saved != null) _restore(saved);
    _watch.reset();
    _watch.start();
    notifyListeners();
  }

  void _toggle(int cell) {
    _board ^= toggleMask(cell);
    _moves++;
    if (_board == 0) {
      _finish();
    } else {
      _save();
    }
    notifyListeners();
  }

  void _finish() {
    _watch.stop();
    _solved = true;
    final date = daily.date;
    final difficulty = daily.difficulty;
    // SharedPreferences updates its cache at once, so reads below are current.
    final solve = SolveResult(
      moves: _moves,
      elapsedMs: elapsedMs,
      solvedOn: CalendarDate.of(model.clock()),
    );
    model.store.recordResult(date, difficulty, solve);
    model.store.clearGame(date, difficulty);
    // An unreadable stored entry is left alone; show the first solve held here.
    _result = model.result(date, difficulty) ?? _result ?? solve;
    model.progressChanged();
  }

  void _save() {
    // Nothing to keep for a finished or untouched puzzle, or an untouched
    // replay. Time alone counts on a first attempt.
    if (_solved || (_moves == 0 && (_result != null || elapsedMs == 0))) return;
    model.store.saveGame(
      daily.date,
      daily.difficulty,
      SavedGame(
        board: _board,
        moves: _moves,
        elapsedMs: elapsedMs,
        history: List.of(_history),
      ),
    );
  }
}
