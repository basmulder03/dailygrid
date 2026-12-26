/// Infinite mode: endless puzzles of random difficulty, kept under `inf|` keys
/// only, so none of them counts in the daily data.
library;

import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/calendar_date.dart';
import '../core/puzzle.dart';
import '../core/registry.dart';
import 'progress_store.dart';
import 'session_slot.dart';

/// The one kept puzzle of each kind, and how many have been solved.
class InfiniteStore {
  InfiniteStore(this._prefs);

  final SharedPreferences _prefs;

  static const _solvedKey = 'inf|solved';
  static final _random = Random.secure();
  static final _noncePattern = RegExp(r'^[0-9a-f]{32}$');

  static String _currentKey(PuzzleKind<Object?, Object?> kind) =>
      'inf|current|${kind.id}';

  int get solved {
    final value = _prefs.get(_solvedKey);
    return value is int ? value : 0;
  }

  /// A new puzzle, which replaces the kept one of [kind].
  InfiniteSlot<P, M> create<P, M>(PuzzleKind<P, M> kind, CalendarDate today) =>
      draft(kind, today)..keep();

  /// A new puzzle, neither made nor stored yet.
  InfiniteSlot<P, M> draft<P, M>(PuzzleKind<P, M> kind, CalendarDate today) {
    final date = today.isBefore(launchDate) ? launchDate : today;
    final nonce = [
      for (var i = 0; i < 16; i++)
        _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
    return InfiniteSlot._(
      this,
      kind,
      entryFor(date, kind.registry),
      nonce,
      Difficulty.values[_random.nextInt(Difficulty.values.length)],
    );
  }

  /// The kept puzzle of [kind], or null if there is none that can be read.
  InfiniteSlot<P, M>? resume<P, M>(PuzzleKind<P, M> kind) {
    try {
      final json = _record(kind);
      if (json == null) return null;
      final nonce = json['nonce'] as String;
      if (!_noncePattern.hasMatch(nonce)) return null;
      return InfiniteSlot._(
        this,
        kind,
        kind.registry.firstWhere((e) => e.version == json['version']),
        nonce,
        Difficulty.values.byName(json['difficulty'] as String),
      );
    } catch (_) {
      // Bad data throws errors as well as exceptions.
      return null;
    }
  }

  Map<String, dynamic>? _record(PuzzleKind<Object?, Object?> kind) {
    try {
      final text = _prefs.getString(_currentKey(kind));
      if (text == null) return null;
      return jsonDecode(text) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }
}

/// One infinite puzzle: no rivals, and no result is stored.
class InfiniteSlot<P, M> implements SessionSlot<P, M> {
  InfiniteSlot._(
    this._store,
    this.kind,
    this._entry,
    this._nonce,
    this.difficulty,
  ) : seed = 'dg1inf|${kind.id}|v${_entry.version}|$_nonce|${difficulty.name}';

  final InfiniteStore _store;
  final GeneratorEntry<P, M> _entry;
  final String _nonce;
  final Difficulty difficulty;
  final String seed;

  @override
  final PuzzleKind<P, M> kind;

  PuzzleEngine<P, M> get engine => _entry.engine;

  P? _puzzle;

  /// Made here and now, unless it was set after being [engine]'s work elsewhere.
  @override
  P get puzzle => _puzzle ??= engine.generate(seed, difficulty);
  set puzzle(P made) => _puzzle = made;

  /// Makes this the kept puzzle of its kind; a kept game stays.
  void keep() {
    if (!_kept) _write(null);
  }

  SolveResult? _result;

  @override
  SolveResult? get result => _result;

  /// False once this puzzle is solved or another has taken its place.
  bool get _kept => _store._record(kind)?['nonce'] == _nonce;

  @override
  SavedGame? load() {
    if (!_kept) return null;
    try {
      final game = _store._record(kind)!['game'] as Map<String, dynamic>;
      return ProgressStore.decodeSavedGame(kind, game);
    } catch (_) {
      // No game yet, or an unreadable one.
      return null;
    }
  }

  @override
  void save(SavedGame game) {
    if (_kept) _write(game);
  }

  void _write(SavedGame? game) => _store._prefs.setString(
    InfiniteStore._currentKey(kind),
    jsonEncode({
      'version': _entry.version,
      'nonce': _nonce,
      'difficulty': difficulty.name,
      if (game != null) 'game': ProgressStore.encodeSavedGame(game),
    }),
  );

  /// Counts the solve, only while the puzzle is still the kept one.
  @override
  SolveResult finish(SolveResult solve) {
    if (_kept) {
      _store._prefs.setInt(InfiniteStore._solvedKey, _store.solved + 1);
      _store._prefs.remove(InfiniteStore._currentKey(kind));
    }
    return _result ??= solve;
  }
}
