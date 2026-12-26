import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/calendar_date.dart';
import '../core/lights_out_kind.dart';
import '../core/puzzle.dart';

/// The first solve of a puzzle. Replays never replace it.
class SolveResult {
  const SolveResult({
    required this.moves,
    required this.elapsedMs,
    required this.solvedOn,
    this.mistakes,
    this.hints,
    this.rivalsBeaten,
    this.rivalCount,
    this.cast,
  });

  final int moves;
  final int elapsedMs;

  /// Rivals this result beat out of [rivalCount]; null in older results.
  final int? rivalsBeaten;
  final int? rivalCount;

  /// Null for puzzles that are not scored on them.
  final int? mistakes;
  final int? hints;

  /// The cast version it was ranked against; null for the engines' own rivals.
  final int? cast;

  /// Local date on which it was solved.
  final CalendarDate solvedOn;
}

/// An unfinished game.
class SavedGame {
  const SavedGame({
    required this.board,
    required this.moves,
    required this.elapsedMs,
    required this.history,
    this.mistakes,
    this.hints,
  });

  /// The puzzle's JSON form of the board.
  final Object board;
  final int moves;
  final int elapsedMs;

  /// Moves that undo can still take back, as JSON values.
  final List<Object> history;

  /// Null for puzzles that are not scored on them.
  final int? mistakes;
  final int? hints;
}

/// Progress per puzzle [kind], date and difficulty.
class ProgressStore {
  ProgressStore(this._prefs);

  final SharedPreferences _prefs;

  /// For the puzzle cache, which lives beside the progress.
  SharedPreferences get prefs => _prefs;

  static const _resultPrefix = 'result|';
  static const _themeKey = 'setting|theme';

  /// Whether the rules of [kind] have been shown.
  bool howToSeen(PuzzleKind<Object?, Object?> kind) =>
      _prefs.containsKey('seen|howto|${kind.id}');

  Future<void> markHowToSeen(PuzzleKind<Object?, Object?> kind) =>
      _prefs.setBool('seen|howto|${kind.id}', true);

  /// The stored name of the chosen theme, or null.
  String? get theme {
    final value = _prefs.get(_themeKey);
    return value is String ? value : null;
  }

  Future<void> saveTheme(String name) => _prefs.setString(_themeKey, name);

  static String _helperKey(PuzzleKind<Object?, Object?> kind, String id) =>
      'setting|helper|${kind.id}|$id';

  /// Whether the play helper [id] of [kind] is on, or null if not chosen.
  bool? helper(PuzzleKind<Object?, Object?> kind, String id) {
    final value = _prefs.get(_helperKey(kind, id));
    return value is bool ? value : null;
  }

  Future<void> saveHelper(
    PuzzleKind<Object?, Object?> kind,
    String id,
    bool on,
  ) => _prefs.setBool(_helperKey(kind, id), on);

  static String _key(
    String type,
    PuzzleKind<Object?, Object?> kind,
    CalendarDate date,
    Difficulty difficulty,
  ) => '$type|${kind.id}|$date|${difficulty.name}';

  /// The entry at [key] decoded by [decode], or null if missing or unreadable.
  T? _read<T>(String key, T Function(Map<String, dynamic> json) decode) {
    try {
      final text = _prefs.getString(key);
      if (text == null) return null;
      return decode(jsonDecode(text) as Map<String, dynamic>);
    } catch (_) {
      // Bad data throws errors as well as exceptions.
      return null;
    }
  }

  static SolveResult _solveResult(Map<String, dynamic> json) => SolveResult(
    moves: json['moves'] as int,
    elapsedMs: json['elapsedMs'] as int,
    solvedOn: CalendarDate.parse(json['solvedOn'] as String),
    mistakes: json['mistakes'] as int?,
    hints: json['hints'] as int?,
    rivalsBeaten: json['rivalsBeaten'] as int?,
    rivalCount: json['rivalCount'] as int?,
    cast: json['cast'] as int?,
  );

  /// [results] on hard, which the unlock shortcut reads.
  Map<CalendarDate, SolveResult> hardResults(
    PuzzleKind<Object?, Object?> kind,
  ) => results(kind, Difficulty.hard);

  /// Every stored result of [kind] at [difficulty], by date. Unreadable ones
  /// are left out.
  Map<CalendarDate, SolveResult> results(
    PuzzleKind<Object?, Object?> kind,
    Difficulty difficulty,
  ) {
    final found = <CalendarDate, SolveResult>{};
    final prefix = '$_resultPrefix${kind.id}|';
    for (final key in _prefs.getKeys()) {
      if (!key.startsWith(prefix) || !key.endsWith('|${difficulty.name}')) {
        continue;
      }
      try {
        final result = _read(key, _solveResult);
        if (result != null) {
          found[CalendarDate.parse(key.split('|')[2])] = result;
        }
      } catch (_) {
        // An unreadable key; skip it.
      }
    }
    return found;
  }

  SolveResult? result(
    CalendarDate date,
    Difficulty difficulty, {
    PuzzleKind<Object?, Object?> kind = lightsOutKind,
  }) => _read(_key('result', kind, date, difficulty), _solveResult);

  /// Stores [result] unless this puzzle already has one.
  Future<void> recordResult(
    CalendarDate date,
    Difficulty difficulty,
    SolveResult result, {
    PuzzleKind<Object?, Object?> kind = lightsOutKind,
  }) async {
    final key = _key('result', kind, date, difficulty);
    if (_prefs.containsKey(key)) return;
    await _prefs.setString(
      key,
      jsonEncode({
        'moves': result.moves,
        'elapsedMs': result.elapsedMs,
        'solvedOn': result.solvedOn.toString(),
        'mistakes': ?result.mistakes,
        'hints': ?result.hints,
        'rivalsBeaten': ?result.rivalsBeaten,
        'rivalCount': ?result.rivalCount,
        'cast': ?result.cast,
      }),
    );
  }

  /// Whether a game of [kind] is saved for [date] and [difficulty], without
  /// reading it.
  bool hasSavedGame(
    CalendarDate date,
    Difficulty difficulty, {
    required PuzzleKind<Object?, Object?> kind,
  }) => _prefs.containsKey(_key('game', kind, date, difficulty));

  /// Reads [encodeSavedGame]. Throws if the values are not a game of [kind].
  static SavedGame decodeSavedGame(
    PuzzleKind<Object?, Object?> kind,
    Map<String, dynamic> json,
  ) {
    final saved = kind.decodeBoard(json['board'], json['history']);
    return SavedGame(
      board: saved.board,
      moves: json['moves'] as int,
      elapsedMs: json['elapsedMs'] as int,
      history: saved.history,
      mistakes: json['mistakes'] as int?,
      hints: json['hints'] as int?,
    );
  }

  static Map<String, Object> encodeSavedGame(SavedGame game) => {
    'board': game.board,
    'moves': game.moves,
    'elapsedMs': game.elapsedMs,
    'history': game.history,
    'mistakes': ?game.mistakes,
    'hints': ?game.hints,
  };

  SavedGame? savedGame(
    CalendarDate date,
    Difficulty difficulty, {
    PuzzleKind<Object?, Object?> kind = lightsOutKind,
  }) => _read(
    _key('game', kind, date, difficulty),
    (json) => decodeSavedGame(kind, json),
  );

  Future<void> saveGame(
    CalendarDate date,
    Difficulty difficulty,
    SavedGame game, {
    PuzzleKind<Object?, Object?> kind = lightsOutKind,
  }) => _prefs.setString(
    _key('game', kind, date, difficulty),
    jsonEncode(encodeSavedGame(game)),
  );

  Future<void> clearGame(
    CalendarDate date,
    Difficulty difficulty, {
    PuzzleKind<Object?, Object?> kind = lightsOutKind,
  }) => _prefs.remove(_key('game', kind, date, difficulty));

  /// Days on which at least one puzzle of any kind was solved on its own date.
  Set<CalendarDate> sameDaySolves() {
    final days = <CalendarDate>{};
    for (final key in _prefs.getKeys()) {
      if (!key.startsWith(_resultPrefix)) continue;
      try {
        // result|puzzle|date|difficulty
        final parts = key.split('|');
        final date = CalendarDate.parse(parts[2]);
        Difficulty.values.byName(parts[3]);
        if (_read(key, _solveResult)?.solvedOn == date) days.add(date);
      } catch (_) {
        // An unreadable key; skip it.
      }
    }
    return days;
  }
}

/// Consecutive days in [days] ending [today], or yesterday while today is open.
int currentStreak(Set<CalendarDate> days, CalendarDate today) {
  var day = days.contains(today) ? today : today.addDays(-1);
  var streak = 0;
  while (days.contains(day)) {
    streak++;
    day = day.addDays(-1);
  }
  return streak;
}
