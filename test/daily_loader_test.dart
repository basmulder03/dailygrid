import 'dart:async';

import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/data/daily_loader.dart';
import 'package:dailygrid/data/pregeneration.dart';
import 'package:dailygrid/data/puzzle_cache.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_puzzle.dart';

const kind = FakeBackgroundKind();
final day = launchDate.addDays(2);

/// A [Generate] that waits for the test to finish each call.
class FakeGenerate {
  final calls = <String>[];
  final _done = <String, Completer<Object?>>{};

  Future<Object?> call(
    PuzzleKind<Object?, Object?> kind,
    CalendarDate date,
    Difficulty difficulty,
  ) {
    final name = difficulty.name;
    calls.add(name);
    return (_done[name] = Completer<Object?>()).future;
  }

  void finish(Difficulty difficulty) =>
      _done[difficulty.name]!.complete('open');

  void fail(Difficulty difficulty) =>
      _done[difficulty.name]!.completeError(StateError('no'));
}

PregenJob job(Difficulty difficulty) => (kind, day, difficulty);

Future<void> settle() => Future<void>.delayed(Duration.zero);

void main() {
  late FakeGenerate generate;
  late SharedPreferences prefs;
  late DailyLoader loader;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    generate = FakeGenerate();
    loader = DailyLoader(cache: PuzzleCache(prefs), generate: generate.call);
  });

  test(
    'generation goes through the injected isolate-boundary function',
    () async {
      final future = loader.load(kind, day, Difficulty.easy);
      expect(generate.calls, ['easy']);
      generate.finish(Difficulty.easy);
      final daily = await future;
      expect(daily.puzzle, 'open');
      expect(daily.seed, 'dg1|fakebg|v1|$day|easy');
      expect(loader.ready(kind, day, Difficulty.easy), same(daily));
    },
  );

  test('puzzles that are not generated in the background are made at once', () {
    final loader = DailyLoader(generate: generate.call);
    expect(loader.ready(const FakeKind(), day, Difficulty.easy), isNotNull);
    expect(generate.calls, isEmpty);
  });

  test('background jobs run one at a time, in order', () async {
    loader.schedule([
      job(Difficulty.easy),
      job(Difficulty.medium),
      job(Difficulty.hard),
    ]);
    expect(generate.calls, ['easy']);
    await settle();
    expect(generate.calls, ['easy']);
    generate.finish(Difficulty.easy);
    await settle();
    expect(generate.calls, ['easy', 'medium']);
    generate.finish(Difficulty.medium);
    await settle();
    generate.finish(Difficulty.hard);
    await settle();
    expect(generate.calls, ['easy', 'medium', 'hard']);
    for (final d in Difficulty.values) {
      expect(loader.ready(kind, day, d), isNotNull);
    }
  });

  test('opening the running job reuses it', () async {
    loader.schedule([job(Difficulty.easy), job(Difficulty.medium)]);
    final opened = loader.load(kind, day, Difficulty.easy);
    final again = loader.load(kind, day, Difficulty.easy);
    expect(again, same(opened));
    generate.finish(Difficulty.easy);
    await opened;
    expect(generate.calls, ['easy', 'medium']);
  });

  test('opening another puzzle starts at once; the queue waits', () async {
    loader.schedule([job(Difficulty.easy), job(Difficulty.medium)]);
    final opened = loader.load(kind, day, Difficulty.hard);
    expect(generate.calls, ['easy', 'hard']);
    generate.finish(Difficulty.easy);
    await settle();
    expect(generate.calls, ['easy', 'hard']);
    generate.finish(Difficulty.hard);
    await opened;
    await settle();
    expect(generate.calls, ['easy', 'hard', 'medium']);
  });

  test('a queued job that is opened meanwhile is not made twice', () async {
    loader.schedule([job(Difficulty.easy), job(Difficulty.medium)]);
    final opened = loader.load(kind, day, Difficulty.medium);
    generate.finish(Difficulty.easy);
    generate.finish(Difficulty.medium);
    await opened;
    await settle();
    expect(generate.calls, ['easy', 'medium']);
  });

  test('pause holds the next job and resume carries on', () async {
    loader.schedule([job(Difficulty.easy), job(Difficulty.medium)]);
    loader.pause();
    generate.finish(Difficulty.easy);
    await settle();
    expect(generate.calls, ['easy']);
    expect(loader.ready(kind, day, Difficulty.easy), isNotNull);
    loader.resume();
    expect(generate.calls, ['easy', 'medium']);
  });

  test('scheduling while paused waits for resume', () {
    loader.pause();
    loader.schedule([job(Difficulty.easy)]);
    expect(generate.calls, isEmpty);
    loader.resume();
    expect(generate.calls, ['easy']);
  });

  test('a failed background job is skipped, quietly', () async {
    loader.schedule([job(Difficulty.easy), job(Difficulty.medium)]);
    generate.fail(Difficulty.easy);
    await settle();
    expect(generate.calls, ['easy', 'medium']);
    expect(loader.ready(kind, day, Difficulty.easy), isNull);
  });

  test('a failed open reports the error and can be tried again', () async {
    final first = loader.load(kind, day, Difficulty.easy);
    final failure = expectLater(first, throwsStateError);
    generate.fail(Difficulty.easy);
    await failure;
    final second = loader.load(kind, day, Difficulty.easy);
    expect(generate.calls, ['easy', 'easy']);
    generate.finish(Difficulty.easy);
    expect((await second).puzzle, 'open');
  });

  test('a made puzzle is cached and found by a new loader', () async {
    final future = loader.load(kind, day, Difficulty.easy);
    generate.finish(Difficulty.easy);
    await future;
    await settle();
    expect(prefs.getKeys(), ['puzzle1|fakebg|v1|$day|easy']);
    final fresh = DailyLoader(
      cache: PuzzleCache(prefs),
      generate: generate.call,
    );
    expect(fresh.ready(kind, day, Difficulty.easy)?.puzzle, 'open');
    expect((await fresh.load(kind, day, Difficulty.easy)).puzzle, 'open');
    expect(generate.calls, ['easy']);
  });

  test('a cached job is not generated again', () async {
    final future = loader.load(kind, day, Difficulty.easy);
    generate.finish(Difficulty.easy);
    await future;
    final other = DailyLoader(
      cache: PuzzleCache(prefs),
      generate: generate.call,
    );
    other.schedule([job(Difficulty.easy)]);
    expect(generate.calls, ['easy']);
  });

  test('without a cache, a puzzle is still made', () async {
    final loader = DailyLoader(generate: generate.call);
    final future = loader.load(kind, day, Difficulty.easy);
    generate.finish(Difficulty.easy);
    expect((await future).puzzle, 'open');
  });
}
