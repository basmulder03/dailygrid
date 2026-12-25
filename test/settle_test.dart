import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/data/app_model.dart';
import 'package:dailygrid/data/game_session.dart';
import 'package:dailygrid/data/progress_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_puzzle.dart';

const _ms100 = Duration(milliseconds: 100);
const _ms900 = Duration(milliseconds: 900);

void main() {
  late AppModel model;

  GameSession<String, String> open() => GameSession(
    model,
    Daily(
      const FakeDeferringKind(),
      const CalendarDate(2026, 12, 8),
      Difficulty.easy,
    ),
  );

  Future<GameSession<String, String>> start() async {
    SharedPreferences.setMockInitialValues({});
    model = AppModel(
      ProgressStore(await SharedPreferences.getInstance()),
      clock: () => DateTime(2026, 12, 8, 12),
    );
    return open()..resume();
  }

  testWidgets('a wrong entry counts after one second, and is saved', (
    tester,
  ) async {
    final s = await start();
    var notified = 0;
    s.addListener(() => notified++);
    s.press('x1');
    await tester.pump(_ms900);
    expect(s.mistakes, 0);
    await tester.pump(_ms100);
    expect(s.mistakes, 1);
    expect(notified, 2);
    expect(open().mistakes, 1);
  });

  testWidgets('going to another target counts, by press or selection', (
    tester,
  ) async {
    final s = await start();
    s.press('x1');
    s.press('o2');
    expect(s.mistakes, 1);
    s.press('x3');
    s.moveTo(3);
    expect(s.mistakes, 1);
    s.moveTo(4);
    expect(s.mistakes, 2);
    expect(open().mistakes, 2);
    s.dispose();
  });

  testWidgets('the same target only restarts the timer', (tester) async {
    final s = await start();
    s.press('x1');
    await tester.pump(_ms900);
    s.press('x1');
    await tester.pump(_ms900);
    expect(s.mistakes, 0);
    s.press('o1');
    await tester.pump(const Duration(seconds: 2));
    expect(s.mistakes, 0);
  });

  testWidgets('pausing counts at once, and only once', (tester) async {
    final s = await start();
    s.press('x1');
    s.pause();
    expect(s.mistakes, 1);
    await tester.pump(const Duration(seconds: 2));
    expect(s.mistakes, 1);
    expect(open().mistakes, 1);
  });

  testWidgets('undo or restart within one second is free', (tester) async {
    final s = await start();
    s.press('x1');
    s.undo();
    s.press('x2');
    s.restart();
    await tester.pump(const Duration(seconds: 2));
    s.pause();
    expect(s.mistakes, 0);
  });

  testWidgets('a reloaded pending entry counts exactly once', (tester) async {
    final s = await start();
    s.press('x1');
    s.dispose();
    expect(open().mistakes, 1);
    expect(open().mistakes, 1);
  });

  testWidgets('solving counts nothing more', (tester) async {
    final s = await start();
    s.press('finish');
    s.pause();
    expect(s.solved, isTrue);
    expect(s.result!.mistakes, 0);
  });
}
