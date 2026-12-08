import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/data/app_model.dart';
import 'package:dailygrid/data/game_session.dart';
import 'package:dailygrid/data/progress_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Preferences exactly as the first released format wrote them. Installed apps
/// hold these: never change the literals.
const stored = <String, Object>{
  'result|lightsout|2026-12-05|easy':
      '{"moves":5,"elapsedMs":42000,"solvedOn":"2026-12-05"}',
  'result|lightsout|2026-12-06|medium':
      '{"moves":10,"elapsedMs":90500,"solvedOn":"2026-12-06"}',
  'result|lightsout|2026-12-07|hard':
      '{"moves":15,"elapsedMs":123456,"solvedOn":"2026-12-07"}',
  // Solved later than its own date: no part of the streak.
  'result|lightsout|2026-12-04|easy':
      '{"moves":6,"elapsedMs":30000,"solvedOn":"2026-12-07"}',
  // Pressed 7 and 0, took 0 back, pressed 12.
  'game|lightsout|2026-12-08|medium':
      '{"board":4920623,"moves":4,"elapsedMs":61000,"history":[7,12]}',
};

void main() {
  const today = CalendarDate(2026, 12, 8);
  const gameKey = 'game|lightsout|2026-12-08|medium';

  test('old results, streak and unfinished game carry over', () async {
    SharedPreferences.setMockInitialValues(Map.of(stored));
    final prefs = await SharedPreferences.getInstance();
    final model = AppModel(
      ProgressStore(prefs),
      clock: () => DateTime(2026, 12, 8, 12),
    );

    for (final (day, difficulty, moves, ms, solvedOn) in [
      (5, Difficulty.easy, 5, 42000, 5),
      (6, Difficulty.medium, 10, 90500, 6),
      (7, Difficulty.hard, 15, 123456, 7),
      (4, Difficulty.easy, 6, 30000, 7),
    ]) {
      final result = model.result(CalendarDate(2026, 12, day), difficulty)!;
      expect(result.moves, moves);
      expect(result.elapsedMs, ms);
      expect(result.solvedOn, CalendarDate(2026, 12, solvedOn));
    }
    expect(model.streak, 3);

    final session = GameSession(model, DailyPuzzle(today, Difficulty.medium));
    expect(session.solved, isFalse);
    expect(session.board, 4920623);
    expect(session.moves, 4);
    expect(session.elapsedMs, 61000);
    expect(session.canUndo, isTrue);

    session.press(3);
    expect(
      prefs.getString(gameKey),
      '{"board":4920371,"moves":5,"elapsedMs":61000,"history":[7,12,3]}',
    );
    session.undo();
    expect(
      prefs.getString(gameKey),
      '{"board":4920623,"moves":6,"elapsedMs":61000,"history":[7,12]}',
    );
    // Reading never rewrites what was stored.
    for (final entry in stored.entries) {
      if (entry.key != gameKey) expect(prefs.get(entry.key), entry.value);
    }
  });
}
