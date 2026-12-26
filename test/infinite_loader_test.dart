import 'dart:async';

import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/sudoku_kind.dart';
import 'package:dailygrid/data/infinite_loader.dart';
import 'package:dailygrid/data/infinite_store.dart';
import 'package:dailygrid/data/progress_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_puzzle.dart';

const _today = CalendarDate(2026, 12, 8);

void main() {
  late SharedPreferences prefs;
  late InfiniteStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'inf|current|sudoku': 'not json'});
    prefs = await SharedPreferences.getInstance();
    store = InfiniteStore(prefs);
  });

  test('the kept puzzle continues; the one ahead waits its turn', () async {
    const kind = SudokuKind();
    const key = 'inf|current|sudoku';
    final loader = InfiniteLoader(store);
    // With real isolates. The corrupt record gives a new puzzle.
    final first = await loader.open(kind, _today);
    await prefs.setString(
      key,
      prefs.getString(key)!.replaceFirst('}', ',"game":1}'),
    );
    final record = prefs.getString(key);
    loader.prefetch(kind, _today);
    final again = await loader.open(kind, _today);
    expect(again.seed, first.seed);
    expect(
      kind.encodePuzzle(again.puzzle as dynamic),
      kind.encodePuzzle(first.puzzle as dynamic),
    );
    expect(prefs.getString(key), record);

    first.finish(const SolveResult(moves: 1, elapsedMs: 1, solvedOn: _today));
    final next = await loader.open(kind, _today);
    expect(next.seed, isNot(first.seed));
    expect(store.resume(kind)!.seed, next.seed);
  });

  test('one job at a time, and a failed one is made again', () async {
    final jobs = <Completer<Object?>>[];
    final loader = InfiniteLoader(
      store,
      generate: (_, _, _) => (jobs..add(Completer())).last.future,
    );
    const kind = FakeBackgroundKind();
    loader.prefetch(kind, _today);
    loader.prefetch(const SudokuKind(), _today);
    await pumpEventQueue();
    expect(jobs, hasLength(1));
    jobs.first.completeError(StateError('no'));
    await pumpEventQueue();
    expect(jobs, hasLength(2));
    jobs.last.complete('open');
    final opened = loader.open(kind, _today);
    await pumpEventQueue();
    jobs.last.complete('open');
    await opened;
    expect(jobs, hasLength(3));
  });
}
