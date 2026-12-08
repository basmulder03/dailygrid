import 'dart:isolate';

import '../core/calendar_date.dart';
import '../core/puzzle.dart';
import '../core/registry.dart';

typedef AnyDaily = Daily<Object?, Object?>;

/// Makes each day's puzzle once, off the UI thread where the kind asks for it.
class DailyLoader {
  final Map<String, AnyDaily> _ready = {};
  final Map<String, Future<AnyDaily>> _pending = {};

  static String _key(
    PuzzleKind<Object?, Object?> kind,
    CalendarDate date,
    Difficulty difficulty,
  ) => '${kind.id}|$date|${difficulty.name}';

  /// The puzzle if it can be had without waiting.
  AnyDaily? ready(
    PuzzleKind<Object?, Object?> kind,
    CalendarDate date,
    Difficulty difficulty,
  ) {
    final key = _key(kind, date, difficulty);
    if (kind.generatesInBackground) return _ready[key];
    return _ready[key] ??= Daily(kind, date, difficulty);
  }

  Future<AnyDaily> load(
    PuzzleKind<Object?, Object?> kind,
    CalendarDate date,
    Difficulty difficulty,
  ) {
    final done = ready(kind, date, difficulty);
    if (done != null) return Future.value(done);
    final key = _key(kind, date, difficulty);
    return _pending[key] ??= _generate(kind, date, difficulty)
        .then((daily) => _ready[key] = daily)
        .whenComplete(() {
          // No value returned: it is this very future, which would then wait
          // for itself.
          _pending.remove(key);
        });
  }

  // Static, so the isolate is sent these three values and nothing else.
  static Future<AnyDaily> _generate(
    PuzzleKind<Object?, Object?> kind,
    CalendarDate date,
    Difficulty difficulty,
  ) async {
    final puzzle = await Isolate.run(
      () => Daily(kind, date, difficulty).puzzle,
    );
    return Daily(kind, date, difficulty, generated: puzzle);
  }
}
