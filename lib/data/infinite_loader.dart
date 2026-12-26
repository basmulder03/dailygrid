import 'dart:isolate';

import '../core/calendar_date.dart';
import '../core/puzzle.dart';
import 'infinite_store.dart';

typedef AnyInfiniteSlot = InfiniteSlot<Object?, Object?>;
typedef InfiniteGenerate =
    Future<Object?> Function(
      PuzzleEngine<Object?, Object?> engine,
      String seed,
      Difficulty difficulty,
    );

// Static: the isolate gets these values only.
Future<Object?> _generateInIsolate(
  PuzzleEngine<Object?, Object?> engine,
  String seed,
  Difficulty difficulty,
) => Isolate.run(() => engine.generate(seed, difficulty));

/// Opens infinite puzzles and keeps one of each kind ahead, in memory only.
class InfiniteLoader {
  InfiniteLoader(this.store, {InfiniteGenerate? generate})
    : _generate = generate ?? _generateInIsolate;

  final InfiniteStore store;
  final InfiniteGenerate _generate;
  final Map<String, Future<AnyInfiniteSlot>> _ahead = {};

  /// Done when the last background job is: they run one at a time.
  Future<void> _last = Future.value();

  /// The kept puzzle of [kind], else the one ahead or a new one, now kept.
  Future<AnyInfiniteSlot> open(
    PuzzleKind<Object?, Object?> kind,
    CalendarDate today,
  ) async {
    final kept = store.resume(kind);
    final slot = await (kept != null
        ? _make(kept)
        : _ahead.remove(kind.id) ?? _make(store.draft(kind, today)));
    return slot..keep();
  }

  /// Makes the next new puzzle of [kind], unless there is one already.
  void prefetch(PuzzleKind<Object?, Object?> kind, CalendarDate today) {
    if (_ahead.containsKey(kind.id)) return;
    final made = _ahead[kind.id] = _make(store.draft(kind, today));
    made.then(
      (_) {},
      onError: (Object _) {
        if (_ahead[kind.id] == made) _ahead.remove(kind.id);
      },
    );
  }

  Future<AnyInfiniteSlot> _make(AnyInfiniteSlot slot) {
    // Such a slot makes its puzzle itself, when first asked.
    if (!slot.kind.generatesInBackground) return Future.value(slot);
    final made = _last.then(
      (_) async =>
          slot
            ..puzzle = await _generate(slot.engine, slot.seed, slot.difficulty),
    );
    _last = made.then((_) {}, onError: (Object _) {});
    return made;
  }
}
