import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/calendar_date.dart';
import '../core/puzzle.dart';

/// The first solve of a puzzle. Replays never replace it.
class SolveResult {
  const SolveResult({
    required this.moves,
    required this.elapsedMs,
    required this.solvedOn,
  });

  final int moves;
  final int elapsedMs;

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
  });

  final int board;
  final int moves;
  final int elapsedMs;

  /// Pressed cells that undo can still take back.
  final List<int> history;
}

class ProgressStore {
  ProgressStore(this._prefs);

  final SharedPreferences _prefs;

  static const _resultPrefix = 'result|lightsout|';

  static String _id(CalendarDate date, Difficulty difficulty) =>
      '$date|${difficulty.name}';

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

  SolveResult? result(CalendarDate date, Difficulty difficulty) => _read(
    '$_resultPrefix${_id(date, difficulty)}',
    (json) => SolveResult(
      moves: json['moves'] as int,
      elapsedMs: json['elapsedMs'] as int,
      solvedOn: CalendarDate.parse(json['solvedOn'] as String),
    ),
  );

  /// Stores [result] unless this puzzle already has one.
  Future<void> recordResult(
    CalendarDate date,
    Difficulty difficulty,
    SolveResult result,
  ) async {
    final key = '$_resultPrefix${_id(date, difficulty)}';
    if (_prefs.containsKey(key)) return;
    await _prefs.setString(
      key,
      jsonEncode({
        'moves': result.moves,
        'elapsedMs': result.elapsedMs,
        'solvedOn': result.solvedOn.toString(),
      }),
    );
  }

  SavedGame? savedGame(CalendarDate date, Difficulty difficulty) => _read(
    'game|lightsout|${_id(date, difficulty)}',
    (json) => SavedGame(
      board: json['board'] as int,
      moves: json['moves'] as int,
      elapsedMs: json['elapsedMs'] as int,
      // Copied, so a wrong element fails here and not at the first undo.
      history: List<int>.from(json['history'] as List<dynamic>),
    ),
  );

  Future<void> saveGame(
    CalendarDate date,
    Difficulty difficulty,
    SavedGame game,
  ) => _prefs.setString(
    'game|lightsout|${_id(date, difficulty)}',
    jsonEncode({
      'board': game.board,
      'moves': game.moves,
      'elapsedMs': game.elapsedMs,
      'history': game.history,
    }),
  );

  Future<void> clearGame(CalendarDate date, Difficulty difficulty) =>
      _prefs.remove('game|lightsout|${_id(date, difficulty)}');

  /// Days on which at least one puzzle was solved on its own date.
  Set<CalendarDate> sameDaySolves() {
    final days = <CalendarDate>{};
    for (final key in _prefs.getKeys()) {
      if (!key.startsWith(_resultPrefix)) continue;
      try {
        final parts = key.substring(_resultPrefix.length).split('|');
        final date = CalendarDate.parse(parts[0]);
        final solved = result(date, Difficulty.values.byName(parts[1]));
        if (solved?.solvedOn == date) days.add(date);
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
