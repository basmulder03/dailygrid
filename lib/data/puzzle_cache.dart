import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/calendar_date.dart';
import '../core/puzzle.dart';
import '../core/registry.dart';

/// Generated puzzles kept on the device. Only an optimisation: an entry that is
/// not exactly what generating gives is dropped and the puzzle made again.
class PuzzleCache {
  PuzzleCache(this._prefs);

  final SharedPreferences _prefs;

  static const _prefix = 'puzzle1|';

  /// Days kept before today, and after it (tomorrow is pregenerated).
  static const daysBefore = 7;
  static const daysAfter = 1;

  static String _key(
    PuzzleKind<Object?, Object?> kind,
    CalendarDate date,
    Difficulty difficulty,
  ) =>
      '$_prefix${kind.id}|v${entryFor(date, kind.registry).version}|$date|'
      '${difficulty.name}';

  /// The cached day, or null if missing or not valid; a bad entry is removed.
  Daily<Object?, Object?>? read(
    PuzzleKind<Object?, Object?> kind,
    CalendarDate date,
    Difficulty difficulty,
  ) {
    final key = _key(kind, date, difficulty);
    try {
      final text = _prefs.getString(key);
      if (text == null) return null;
      final json = jsonDecode(text) as Map<String, dynamic>;
      final puzzle = kind.decodePuzzle(json['puzzle'], difficulty);
      final daily = Daily(kind, date, difficulty, generated: puzzle);
      if (json['seed'] != daily.seed) throw const FormatException('seed');
      return daily;
    } catch (_) {
      // Bad data throws errors as well as exceptions.
      _prefs.remove(key);
      return null;
    }
  }

  Future<void> write(Daily<Object?, Object?> daily) async {
    final puzzle = daily.kind.encodePuzzle(daily.puzzle);
    if (puzzle == null) return;
    await _prefs.setString(
      _key(daily.kind, daily.date, daily.difficulty),
      jsonEncode({'seed': daily.seed, 'puzzle': puzzle}),
    );
  }

  /// Drops puzzles of days outside the window around [today], and entries that
  /// are not in the current key format. Progress is never touched.
  Future<void> prune(CalendarDate today) async {
    final oldest = today.addDays(-daysBefore);
    final newest = today.addDays(daysAfter);
    for (final key in _prefs.getKeys().toList()) {
      if (!key.startsWith('puzzle')) continue;
      var keep = false;
      try {
        // puzzle1|kind|vN|date|difficulty
        final parts = key.split('|');
        final date = CalendarDate.parse(parts[3]);
        Difficulty.values.byName(parts[4]);
        keep =
            parts.length == 5 &&
            parts[0] == 'puzzle1' &&
            !date.isBefore(oldest) &&
            !date.isAfter(newest);
      } catch (_) {
        // Wrong format: drop it.
      }
      if (!keep) await _prefs.remove(key);
    }
  }
}
