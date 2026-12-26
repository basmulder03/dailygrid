import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/calendar_date.dart';
import '../core/hint.dart';
import '../core/lights_out_explain.dart';
import '../core/puzzle.dart';
import '../core/registry.dart';
import 'app_model.dart';
import 'daily_slot.dart';
import 'progress_store.dart';
import 'session_slot.dart';

/// One attempt at a puzzle: timer, counts, saving and the first result. The
/// board itself is up to [rules], where it is kept up to [slot].
class GameSession<P, M> extends ChangeNotifier {
  GameSession(AppModel model, Daily<P, M> daily)
    : this.withSlot(model, DailySlot(model, daily));

  GameSession.withSlot(this.model, this.slot)
    : rules = slot.kind.rules(slot.puzzle) {
    _result = slot.result;
    final result = _result;
    if (result != null) {
      // Already solved: show the scoreboard, even if a replay is unfinished.
      _solved = true;
      _moves = result.moves;
      _baseMs = result.elapsedMs;
      _mistakes = result.mistakes ?? 0;
      _hints = result.hints ?? 0;
    } else {
      _restoreSaved();
    }
  }

  final AppModel model;
  final SessionSlot<P, M> slot;

  /// The day's puzzle; only for a daily session.
  Daily<P, M> get daily => (slot as DailySlot<P, M>).daily;

  /// A replay starts on new rules, so nothing of an earlier attempt stays.
  PuzzleRules<M> rules;

  late final Stopwatch _watch = model.stopwatch();
  int _moves = 0;
  int _mistakes = 0;
  int _hints = 0;
  int _baseMs = 0;
  bool _solved = false;
  bool _firstSolve = false;
  bool _held = false;
  SolveResult? _result;
  HintExplanation? _openHint;
  Timer? _settleTimer;

  /// While it runs, undo and restart take a pending entry back uncounted.
  Timer? _graceTimer;

  static const _settleAfter = Duration(milliseconds: 2500);
  static const _grace = Duration(seconds: 1);

  /// The explained hint on screen, until it is filled in or closed. The timer
  /// stands still meanwhile.
  HintExplanation? get openHint => _openHint;

  /// The board in its saved form.
  Object get board => rules.encode().board;
  int get moves => _moves;
  int get mistakes => _mistakes;
  int get hints => _hints;
  int get elapsedMs => _baseMs + _watch.elapsedMilliseconds;
  bool get solved => _solved;

  /// Whether the solve just made here is the one that was stored, not a replay
  /// or a result read back.
  bool get firstSolve => _solved && _firstSolve;

  /// Not while a hint is open: the hint is about the board as it is.
  bool get canUndo => !_solved && _openHint == null && rules.canUndo;

  /// The first solve, which is the one that counts.
  SolveResult? get result => _result;

  bool get _penalised => slot.kind.ranking == Ranking.timeWithPenalties;

  /// Where moves are ranked, only a hinted game stores its hints.
  int? get _storedHints => _penalised || _hints > 0 ? _hints : null;

  void _restoreSaved() {
    final saved = slot.load();
    if (saved == null) return;
    try {
      rules.restore(SavedBoard(saved.board, saved.history));
    } on FormatException {
      // Not a board of this puzzle: start over, counts and all.
      return;
    }
    _moves = saved.moves;
    _mistakes = saved.mistakes ?? 0;
    _hints = saved.hints ?? 0;
    _baseMs = saved.elapsedMs;
    // An entry still pending when the app went away has been left to stand.
    if (_settle()) _save();
  }

  /// Counts the pending entry of rules that defer mistakes, unless it is on
  /// [keep]. The caller saves.
  bool _settle({int? keep}) {
    if (_solved || !(_deferring?.settle(keep: keep) ?? false)) return false;
    _mistakes++;
    return true;
  }

  /// The rules, if they defer mistakes.
  DefersMistakes<M>? get _deferring {
    final Object current = rules;
    return current is DefersMistakes<M> && current.deferred ? current : null;
  }

  void _saveAndNotify() {
    _save();
    notifyListeners();
  }

  /// Counts the pending entry now.
  void settle() {
    _cancelTimers();
    if (_settle()) {
      _saveAndNotify();
    } else if (_deferring != null) {
      // The mark of an entry counted before shows again.
      notifyListeners();
    }
  }

  /// Counts a pending entry that has stood too long to be taken back.
  void _settleStood() {
    if (!(_graceTimer?.isActive ?? false)) _settle();
  }

  /// The player has gone to [target], leaving any entry pending elsewhere.
  void moveTo(int target) {
    if (_settle(keep: target)) _saveAndNotify();
  }

  void resume() {
    if (!_solved && !_held && _openHint == null) _watch.start();
  }

  /// Stops the timer until [release], even if [resume] is called meanwhile.
  void hold() {
    _held = true;
    pause();
  }

  void release() {
    _held = false;
    resume();
  }

  /// Stops the timer, counts a pending mistake and saves.
  void pause() {
    _watch.stop();
    _cancelTimers();
    final settled = _settle();
    _save();
    if (settled) notifyListeners();
  }

  /// Shows why the next cell can be filled in, or what is wrong. It counts as
  /// a hint from now on, whatever happens to it next. Where moves are ranked,
  /// it also adds to them.
  void showHint() {
    final Object explaining = rules;
    if (_solved || _openHint != null || explaining is! ExplainsHints) return;
    final hint = explaining.explainHint();
    if (hint == null) return;
    _openHint = hint;
    _hints++;
    if (!_penalised) _moves += lightsOutHintMoves;
    // Saves too, so the count is kept.
    pause();
    notifyListeners();
  }

  /// Puts the open hint's value in its cell and locks it. It counts as a move,
  /// like the hint did before it was explained; the hint itself was counted
  /// when it was shown.
  void fillHint() {
    final hint = _openHint;
    final Object explaining = rules;
    if (hint == null || explaining is! ExplainsHints) return;
    _openHint = null;
    resume();
    if (explaining.fillHint(hint) == MoveResult.ignored) {
      notifyListeners();
      return;
    }
    _moved();
  }

  /// Hides the open hint without filling it in. It stays counted.
  void closeHint() {
    if (_openHint == null) return;
    _openHint = null;
    resume();
    notifyListeners();
  }

  void press(M move) {
    if (_solved || _openHint != null) return;
    final settled = _settle(keep: _deferring?.targetOf(move));
    final result = rules.apply(move);
    if (result != MoveResult.ignored) _armSettle();
    switch (result) {
      case MoveResult.ignored:
        if (settled) _saveAndNotify();
        return;
      case MoveResult.applied:
        break;
      case MoveResult.continued:
        _saveAndNotify();
        return;
      case MoveResult.mistake:
        _mistakes++;
      case MoveResult.hint:
        _hints++;
    }
    _moved();
  }

  /// Restarts the wait before a pending entry counts.
  void _armSettle() {
    if (_deferring == null) return;
    _settleTimer?.cancel();
    _settleTimer = Timer(_settleAfter, settle);
    _graceTimer?.cancel();
    _graceTimer = Timer(_grace, () {});
  }

  void _cancelTimers() {
    _settleTimer?.cancel();
    _graceTimer?.cancel();
  }

  /// Takes back the last move. It counts as a move.
  void undo() {
    if (!canUndo) return;
    _settleStood();
    if (!rules.undo()) return;
    // Undo can bring back an entry that is still to be counted.
    _armSettle();
    _moved();
  }

  /// Back to the starting board; time and counts carry on.
  void restart() {
    if (_solved) return;
    _openHint = null;
    resume();
    _settleStood();
    _cancelTimers();
    rules.restart();
    _saveAndNotify();
  }

  /// Another attempt at a solved puzzle, carrying on an unfinished one. The
  /// first result stays.
  void replay() {
    _solved = false;
    _openHint = null;
    rules = slot.kind.rules(slot.puzzle);
    _moves = 0;
    _mistakes = 0;
    _hints = 0;
    _baseMs = 0;
    _cancelTimers();
    // Before restoring, which may save the time.
    _watch.reset();
    _restoreSaved();
    resume();
    notifyListeners();
  }

  void _moved() {
    _moves++;
    if (rules.solved) {
      _finish();
    } else {
      _save();
    }
    notifyListeners();
  }

  void _finish() {
    _watch.stop();
    _cancelTimers();
    _solved = true;
    _firstSolve = _result == null;
    final solve = slot.finish(
      SolveResult(
        moves: _moves,
        elapsedMs: elapsedMs,
        solvedOn: CalendarDate.of(model.clock()),
        mistakes: _penalised ? _mistakes : null,
        hints: _storedHints,
      ),
    );
    // An unreadable stored entry is left alone; show the first solve held here.
    _result = slot.result ?? _result ?? solve;
    model.progressChanged();
  }

  void _save() {
    // Nothing to keep for a finished or untouched puzzle, or an untouched
    // replay. Time alone counts on a first attempt, and so does a shown hint.
    if (_solved ||
        (_moves == 0 &&
            _hints == 0 &&
            _mistakes == 0 &&
            (_result != null || elapsedMs == 0))) {
      return;
    }
    final saved = rules.encode();
    slot.save(
      SavedGame(
        board: saved.board,
        moves: _moves,
        elapsedMs: elapsedMs,
        history: saved.history,
        mistakes: _penalised ? _mistakes : null,
        hints: _storedHints,
      ),
    );
    // The home screen shows saved games. This also runs while the game screen
    // is being disposed, so tell it once the framework is done with the tree.
    scheduleMicrotask(model.progressChanged);
  }

  @override
  void dispose() {
    _cancelTimers();
    super.dispose();
  }
}
