import 'package:flutter/foundation.dart';

import '../core/calendar_date.dart';
import '../core/cast.dart' as cast_core;
import '../core/lights_out_kind.dart';
import '../core/placement.dart' as placing;
import '../core/puzzle.dart';
import '../core/registry.dart';
import 'cast_names.dart';
import 'daily_loader.dart';
import 'pregeneration.dart';
import 'progress_store.dart';
import 'unlock.dart';
import 'puzzle_cache.dart';

typedef Clock = DateTime Function();

/// Which colours to use; [system] follows the device.
enum ThemeSetting { system, light, dark }

/// How far a day or a puzzle is: nothing done, a game under way, or all solved.
enum DayStatus { untouched, inProgress, solved }

/// Today's date, the day being looked at, and the progress on disk.
class AppModel extends ChangeNotifier {
  AppModel(
    this.store, {
    this.clock = DateTime.now,
    this.stopwatch = Stopwatch.new,
    Generate? generate,
    List<String>? castNames,
    this.castFrom = cast_core.castFrom,
  }) : castNames = castNames ?? defaultCastNames,
       _today = CalendarDate.of(clock()),
       dailies = DailyLoader(
         cache: PuzzleCache(store.prefs),
         generate: generate,
       ) {
    _selected = _clamp(_today);
  }

  final ProgressStore store;
  final Clock clock;

  /// Makes the timer of a game.
  final Stopwatch Function() stopwatch;
  final DailyLoader dailies;

  /// What the cast is called on this device, by cast slot.
  final List<String> castNames;

  /// The first day of the cast.
  final CalendarDate castFrom;
  CalendarDate _today;
  late CalendarDate _selected;
  List<PuzzleKind<Object?, Object?>> _kinds = [];
  (PuzzleKind<Object?, Object?>, Difficulty)? _lastOpened;

  ThemeSetting get theme =>
      ThemeSetting.values.asNameMap()[store.theme] ?? ThemeSetting.system;

  void setTheme(ThemeSetting theme) {
    // SharedPreferences updates its cache at once.
    store.saveTheme(theme.name);
    notifyListeners();
  }

  /// Whether the play helper [id] of [kind] is on; [defaultOn] if not chosen.
  bool helperOn(
    PuzzleKind<Object?, Object?> kind,
    String id, {
    required bool defaultOn,
  }) => store.helper(kind, id) ?? defaultOn;

  void setHelper(PuzzleKind<Object?, Object?> kind, String id, bool on) {
    store.saveHelper(kind, id, on);
    notifyListeners();
  }

  CalendarDate get today => _today;
  CalendarDate get selected => _selected;

  /// False while the device date is before the first puzzle.
  bool get launched => !_today.isBefore(launchDate);

  int get streak => currentStreak(store.sameDaySolves(), _today);

  SolveResult? result(
    CalendarDate date,
    Difficulty difficulty, {
    PuzzleKind<Object?, Object?> kind = lightsOutKind,
  }) => store.result(date, difficulty, kind: kind);

  /// Per difficulty of [kind] on [date]: solved, or a game still open.
  List<DayStatus> difficultyStatus(
    PuzzleKind<Object?, Object?> kind,
    CalendarDate date,
  ) => [
    for (final d in Difficulty.values)
      result(date, d, kind: kind) != null
          ? DayStatus.solved
          : store.hasSavedGame(date, d, kind: kind)
          ? DayStatus.inProgress
          : DayStatus.untouched,
  ];

  /// How far [kind] is on [date]: solved when all difficulties are, in
  /// progress when an unsolved one has a saved game.
  DayStatus status(PuzzleKind<Object?, Object?> kind, CalendarDate date) {
    final each = difficultyStatus(kind, date);
    if (each.every((s) => s == DayStatus.solved)) return DayStatus.solved;
    return each.contains(DayStatus.inProgress)
        ? DayStatus.inProgress
        : DayStatus.untouched;
  }

  /// Whether any of [kinds] has an unsolved game saved on [date].
  bool hasUnfinished(
    CalendarDate date,
    List<PuzzleKind<Object?, Object?>> kinds,
  ) => kinds.any(
    (k) => !k.withheldOn(date) && status(k, date) == DayStatus.inProgress,
  );

  /// The cast version for a solve of the puzzle of [date] that is not stored
  /// yet. A stored result keeps its own.
  int? castOn(CalendarDate date) =>
      cast_core.castVersionOn(date, from: castFrom);

  /// The rivals [daily] is ranked against: the cast of version [cast], or the
  /// engine's own if null.
  List<RivalResult> rivalsFor(AnyDaily daily, int? cast) =>
      cast == null ? daily.rivals() : cast_core.castRivals(daily, castNames);

  final Map<String, (int, int)?> _oldRivals = {};
  final Set<String> _loading = {};
  bool _disposed = false;

  /// Rivals beaten and rivals in all for a hard result; null if not known yet.
  (int, int)? _beaten(
    PuzzleKind<Object?, Object?> kind,
    CalendarDate date,
    SolveResult result,
  ) {
    final stored = result.rivalsBeaten;
    final count = result.rivalCount;
    if (stored != null && count != null) return (stored, count);
    final key = '${kind.id}|$date';
    final known = _oldRivals[key];
    if (known != null) return known;
    // Old result: use the puzzle if at hand, else load it once and refresh.
    final daily = dailies.ready(kind, date, Difficulty.hard);
    if (daily != null) return _oldRivals[key] = _count(kind, daily, result);
    if (_loading.add(key)) {
      dailies
          .load(kind, date, Difficulty.hard)
          .then(
            (loaded) {
              _oldRivals[key] = _count(kind, loaded, result);
              if (!_disposed) notifyListeners();
            },
            onError: (Object _) {
              // Stays unknown, and is not tried again until the app restarts.
            },
          );
    }
    return null;
  }

  (int, int) _count(
    PuzzleKind<Object?, Object?> kind,
    AnyDaily daily,
    SolveResult result,
  ) {
    final you = _asRow(result);
    final rivals = rivalsFor(daily, result.cast);
    return (
      rivals.where((r) => kind.ranking.compare(you, r) < 0).length,
      rivals.length,
    );
  }

  static RivalResult _asRow(SolveResult result) => RivalResult(
    name: 'You',
    moves: result.moves,
    timeMs: result.elapsedMs,
    mistakes: result.mistakes ?? 0,
    hints: result.hints ?? 0,
  );

  /// Whether [result] of [daily] beats every other day's stored result of the
  /// same kind and difficulty.
  bool isPersonalBest(AnyDaily daily, SolveResult result) =>
      placing.personalBest(_asRow(result), [
        for (final MapEntry(:key, :value)
            in store.results(daily.kind, daily.difficulty).entries)
          if (key != daily.date) _asRow(value),
      ], daily.kind.ranking);

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// Whether the last hard solves of [kind] open every difficulty.
  bool hasShortcut(PuzzleKind<Object?, Object?> kind) {
    final solves = <HardSolve>[];
    for (final entry in store.hardResults(kind).entries) {
      final beaten = _beaten(kind, entry.key, entry.value);
      solves.add(
        HardSolve(
          date: entry.key,
          solvedOn: entry.value.solvedOn,
          hints: entry.value.hints,
          beaten: beaten?.$1,
          rivals: beaten?.$2,
        ),
      );
    }
    return unlockShortcut(solves);
  }

  /// Why [difficulty] of [kind] on [date] cannot be opened, or null if it can.
  Lock? lockReason(
    PuzzleKind<Object?, Object?> kind,
    CalendarDate date,
    Difficulty difficulty,
  ) => kind.withheldOn(date)
      ? const Lock.notReleased()
      : lockFor(
          difficulty,
          solved: (d) => result(date, d, kind: kind) != null,
          shortcut: hasShortcut(kind),
        );

  CalendarDate _clamp(CalendarDate date) {
    if (date.isAfter(_today)) date = _today;
    return date.isBefore(launchDate) ? launchDate : date;
  }

  void select(CalendarDate date) {
    _selected = _clamp(date);
    _pregenerate();
    notifyListeners();
  }

  /// Re-reads the clock. Someone looking at today moves on to the new today.
  void refreshDay() {
    final now = CalendarDate.of(clock());
    if (now == _today) return;
    final followToday = _selected == _clamp(_today);
    _today = now;
    _selected = _clamp(followToday ? now : _selected);
    _pregenerate();
    notifyListeners();
  }

  /// Starts making the puzzles of [kinds] in the background, most wanted first.
  void startPregeneration(List<PuzzleKind<Object?, Object?>> kinds) {
    _kinds = kinds;
    _pregenerate();
  }

  /// Remembers which puzzle was opened, to make its neighbours first.
  void opened(PuzzleKind<Object?, Object?> kind, Difficulty difficulty) =>
      _lastOpened = (kind, difficulty);

  /// The app went to the background: no new job starts.
  void pausePregeneration() => dailies.pause();

  /// The app is back: look again at what is missing and carry on.
  void resumePregeneration() {
    _pregenerate();
    dailies.resume();
  }

  void _pregenerate() {
    if (_kinds.isEmpty || !launched) return;
    dailies.cache?.prune(_today).ignore();
    dailies.schedule(
      pregenerationOrder(
        today: _today,
        selected: _selected,
        kinds: _kinds,
        isReady: (kind, date, difficulty) =>
            dailies.ready(kind, date, difficulty) != null,
        lastOpened: _lastOpened,
      ),
    );
  }

  /// Call after progress changed.
  void progressChanged() => notifyListeners();
}
