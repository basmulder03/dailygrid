import 'package:flutter/foundation.dart';

import '../core/calendar_date.dart';
import '../core/lights_out_kind.dart';
import '../core/puzzle.dart';
import '../core/registry.dart';
import 'daily_loader.dart';
import 'progress_store.dart';

typedef Clock = DateTime Function();

/// Which colours to use; [system] follows the device.
enum ThemeSetting { system, light, dark }

/// Today's date, the day being looked at, and the progress on disk.
class AppModel extends ChangeNotifier {
  AppModel(
    this.store, {
    this.clock = DateTime.now,
    this.stopwatch = Stopwatch.new,
  }) : _today = CalendarDate.of(clock()) {
    _selected = _clamp(_today);
  }

  final ProgressStore store;
  final Clock clock;

  /// Makes the timer of a game.
  final Stopwatch Function() stopwatch;
  final DailyLoader dailies = DailyLoader();
  CalendarDate _today;
  late CalendarDate _selected;

  ThemeSetting get theme =>
      ThemeSetting.values.asNameMap()[store.theme] ?? ThemeSetting.system;

  void setTheme(ThemeSetting theme) {
    // SharedPreferences updates its cache at once.
    store.saveTheme(theme.name);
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

  CalendarDate _clamp(CalendarDate date) {
    if (date.isAfter(_today)) date = _today;
    return date.isBefore(launchDate) ? launchDate : date;
  }

  void select(CalendarDate date) {
    _selected = _clamp(date);
    notifyListeners();
  }

  /// Re-reads the clock. Someone looking at today moves on to the new today.
  void refreshDay() {
    final now = CalendarDate.of(clock());
    if (now == _today) return;
    final followToday = _selected == _clamp(_today);
    _today = now;
    _selected = _clamp(followToday ? now : _selected);
    notifyListeners();
  }

  /// Call after progress changed.
  void progressChanged() => notifyListeners();
}
