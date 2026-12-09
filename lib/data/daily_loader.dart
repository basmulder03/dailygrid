import 'dart:async';
import 'dart:isolate';

import '../core/calendar_date.dart';
import '../core/puzzle.dart';
import '../core/registry.dart';
import 'pregeneration.dart';
import 'puzzle_cache.dart';

typedef AnyDaily = Daily<Object?, Object?>;

/// Makes a puzzle off the UI thread. It must give what `Daily(...).puzzle` gives.
typedef Generate =
    Future<Object?> Function(
      PuzzleKind<Object?, Object?> kind,
      CalendarDate date,
      Difficulty difficulty,
    );

// Static, so the isolate is sent these three values and nothing else.
Future<Object?> _generateInIsolate(
  PuzzleKind<Object?, Object?> kind,
  CalendarDate date,
  Difficulty difficulty,
) => Isolate.run(() => Daily(kind, date, difficulty).puzzle);

/// Makes each day's puzzle once, off the UI thread where the kind asks for it.
///
/// Opening a puzzle starts generating it at once. Background jobs from
/// [schedule] run one at a time, and only while nothing else is generating.
class DailyLoader {
  DailyLoader({this.cache, Generate? generate})
    : _generate = generate ?? _generateInIsolate;

  final PuzzleCache? cache;
  final Generate _generate;
  final Map<String, AnyDaily> _ready = {};
  final Map<String, Future<AnyDaily>> _pending = {};
  List<PregenJob> _queue = [];
  bool _paused = false;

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
    final known = _ready[key];
    if (known != null) return known;
    if (!kind.generatesInBackground) {
      return _ready[key] = Daily(kind, date, difficulty);
    }
    final cached = cache?.read(kind, date, difficulty);
    if (cached != null) _ready[key] = cached;
    return cached;
  }

  /// With [store] false, a puzzle made here is kept in memory only: nothing is
  /// written to the device cache.
  Future<AnyDaily> load(
    PuzzleKind<Object?, Object?> kind,
    CalendarDate date,
    Difficulty difficulty, {
    bool store = true,
  }) {
    final done = ready(kind, date, difficulty);
    if (done != null) return Future.value(done);
    return _start(kind, date, difficulty, store: store);
  }

  /// Replaces the background jobs by [jobs], in order. Nothing running stops.
  void schedule(List<PregenJob> jobs) {
    _queue = List.of(jobs);
    _next();
  }

  /// No new background job starts until [resume]; a running one finishes.
  void pause() => _paused = true;

  void resume() {
    _paused = false;
    _next();
  }

  Future<AnyDaily> _start(
    PuzzleKind<Object?, Object?> kind,
    CalendarDate date,
    Difficulty difficulty, {
    bool store = true,
  }) {
    final key = _key(kind, date, difficulty);
    return _pending[key] ??= Future.sync(() => _generate(kind, date, difficulty))
        .then((puzzle) {
          final daily = Daily(kind, date, difficulty, generated: puzzle);
          _ready[key] = daily;
          // Only an optimisation: failing to store it is no failure.
          if (store) cache?.write(daily).ignore();
          return daily;
        })
        .whenComplete(() {
          // No value returned: it is this very future, which would then wait
          // for itself.
          _pending.remove(key);
          _next();
        });
  }

  void _next() {
    while (!_paused && _pending.isEmpty && _queue.isNotEmpty) {
      final (kind, date, difficulty) = _queue.removeAt(0);
      if (ready(kind, date, difficulty) != null) continue;
      // A failed job is skipped: the next schedule may try it again.
      _start(kind, date, difficulty).then((_) {}, onError: (Object _) {});
    }
  }
}
