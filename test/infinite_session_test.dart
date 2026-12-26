import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/data/app_model.dart';
import 'package:dailygrid/data/game_session.dart';
import 'package:dailygrid/data/infinite_store.dart';
import 'package:dailygrid/data/progress_store.dart';
import 'package:dailygrid/ui/puzzles.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _today = CalendarDate(2026, 12, 8);

void main() {
  late SharedPreferences prefs;
  late AppModel model;
  late InfiniteStore store;

  Future<void> start([Map<String, Object> values = const {}]) async {
    SharedPreferences.setMockInitialValues(Map.of(values));
    prefs = await SharedPreferences.getInstance();
    model = AppModel(
      ProgressStore(prefs),
      clock: () => DateTime(2026, 12, 8, 12),
    );
    store = InfiniteStore(prefs);
  }

  Map<String, Object?> dailyData() => {
    for (final key in prefs.getKeys())
      if (!key.startsWith('inf|')) key: prefs.get(key),
  };

  for (final view in puzzleViews) {
    final kind = view.kind;
    test('${kind.id}: save, resume and solve count only once', () async {
      // Yesterday solved on its day, so there is a streak to keep.
      await start({
        'result|${kind.id}|2026-12-07|easy':
            '{"moves":1,"elapsedMs":1,"solvedOn":"2026-12-07"}',
        'game|${kind.id}|$_today|easy': 'kept as it is',
      });
      final before = dailyData();
      final streak = model.streak;
      List<Object?> locks() => [
        for (final d in Difficulty.values)
          model.lockReason(kind, _today, d) == null,
      ];
      final unlocked = locks();

      final slot = store.create(kind, _today);
      final moves = entryFor(_today, kind.registry).engine.solve(slot.puzzle)!;
      final first = GameSession.withSlot(model, slot)..press(moves.first);
      expect(first.solved, isFalse);
      first.pause();

      final resumed = store.resume(kind)!;
      expect(resumed.seed, slot.seed);
      final second = GameSession.withSlot(model, resumed);
      expect(second.moves, 1);
      expect(second.board, first.board);
      moves.skip(1).forEach(second.press);
      expect(second.solved, isTrue);
      expect(second.firstSolve, isTrue);
      expect(second.result!.cast, isNull);
      expect(second.result!.rivalCount, isNull);
      expect(store.solved, 1);
      expect(store.resume(kind), isNull);

      // Neither reopening, replaying nor a stale session counts again.
      second.pause();
      expect(GameSession.withSlot(model, resumed).solved, isTrue);
      second.replay();
      moves.forEach(second.press);
      moves.skip(1).forEach(first.press);
      first.pause();
      expect(store.solved, 1);
      expect(store.resume(kind), isNull);

      expect(dailyData(), before);
      expect(model.streak, streak);
      expect(locks(), unlocked);
    });
  }

  test('a missing or corrupt record gives no puzzle', () async {
    final kind = puzzleViews.first.kind;
    await start();
    expect(store.resume(kind), isNull);
    final nonce = '0' * 32;
    for (final bad in [
      'not json',
      '[]',
      '{}',
      '{"version":99,"nonce":"$nonce","difficulty":"easy"}',
      '{"version":1,"nonce":"x","difficulty":"easy"}',
      '{"version":1,"nonce":"$nonce","difficulty":"extreme"}',
    ]) {
      await prefs.setString('inf|current|${kind.id}', bad);
      expect(store.resume(kind), isNull, reason: bad);
    }
    // An unreadable game starts the same puzzle over.
    await prefs.setString(
      'inf|current|${kind.id}',
      '{"version":1,"nonce":"$nonce","difficulty":"easy","game":1}',
    );
    final slot = store.resume(kind)!;
    expect(GameSession.withSlot(model, slot).moves, 0);
  });
}
