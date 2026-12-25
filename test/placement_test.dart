import 'package:dailygrid/core/placement.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/ui/lights_out_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_puzzle.dart';
import 'pump.dart';

RivalResult _r(int timeMs, {String name = 'r', int moves = 1}) =>
    RivalResult(name: name, moves: moves, timeMs: timeMs);

const _timed = Ranking.timeWithPenalties;

({int beaten, int of, int stars, String? ahead}) _place(
  int you,
  List<int> rivals,
) {
  final row = _r(you);
  return placement(
    [row, for (final t in rivals) _r(t, name: 'r$t')],
    row,
    _timed,
  );
}

String _stored(int timeMs, String date) =>
    '{"moves":1,"elapsedMs":$timeMs,"solvedOn":"$date","mistakes":0,"hints":0}';

/// Solves today's fake puzzle, after [earlier] stored results.
Future<void> _solve(
  WidgetTester tester, {
  Map<String, Object> earlier = const {},
  double textScale = 1,
}) async {
  await pumpPhone(
    tester,
    prefs: {'seen|howto|fake': true, ...earlier},
    puzzles: const [FakeView()],
    textScale: textScale,
  );
  await openDifficulty(tester, 'fake');
  await tapAndSettle(tester, find.byKey(const ValueKey('difficulty-easy')));
  await tapAndSettle(tester, find.text('finish'));
}

const _best = 'New personal best!';
const _summary = '3 of 3 stars. You beat 1 of 1 rival.';
const _slower = {'result|fake|2026-12-07|easy': 60000};

void main() {
  test('first, last and in between', () {
    expect(_place(1, [2, 3]), (beaten: 2, of: 2, stars: 3, ahead: null));
    expect(_place(9, [3, 2]), (beaten: 0, of: 2, stars: 1, ahead: 'r3'));
    expect(_place(5, [9, 1, 4, 7]).ahead, 'r4');
  });

  test('a tie is neither beaten nor ahead', () {
    expect(_place(5, [5, 5]), (beaten: 0, of: 2, stars: 1, ahead: null));
    expect(_place(5, [4, 5, 6]), (beaten: 1, of: 3, stars: 1, ahead: 'r4'));
  });

  test('ties follow the ranking, penalties and moves included', () {
    const you = RivalResult(name: 'You', moves: 5, timeMs: 10);
    final rows = [_r(1, moves: 6), _r(20, moves: 5, name: 'slow')];
    expect(placement(rows, you, Ranking.movesThenTime).beaten, 2);
    expect(placement(rows, you, _timed).ahead, 'r');
  });

  test('star thresholds at 5 and 12 rivals', () {
    for (final (of, stars) in [
      (5, [1, 1, 1, 2, 3, 3]),
      (12, [1, 1, 1, 1, 1, 1, 2, 2, 2, 3, 3, 3, 3]),
    ]) {
      for (var beaten = 0; beaten <= of; beaten++) {
        final got = _place(100, [
          for (var i = 0; i < of; i++) i < beaten ? 200 : 50,
        ]);
        expect(got.stars, stars[beaten], reason: '$beaten of $of');
      }
    }
  });

  test('a personal best beats every earlier result, of which one exists', () {
    expect(personalBest(_r(5), [], _timed), isFalse);
    expect(personalBest(_r(5), [_r(6), _r(9)], _timed), isTrue);
    expect(personalBest(_r(5), [_r(6), _r(5)], _timed), isFalse);
    expect(personalBest(_r(5), [_r(4)], _timed), isFalse);
  });

  testWidgets('a fresh best shows stars, placement and the best line', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _solve(
      tester,
      earlier: {
        for (final MapEntry(:key, :value) in _slower.entries)
          key: _stored(value, '2026-12-07'),
      },
    );
    expect(find.bySemanticsLabel(_summary), findsOneWidget);
    expect(find.text('You beat 1 of 1 rival'), findsOneWidget);
    expect(find.textContaining('Just ahead'), findsNothing);
    expect(find.text(_best), findsOneWidget);

    // A replay shows the first result, which is no longer news.
    await tapAndSettle(tester, find.text('Play again'));
    await tapAndSettle(tester, find.text('finish'));
    expect(find.text(_best), findsNothing);

    // Nor is it on reopening.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await openDifficulty(tester, 'fake');
    await tapAndSettle(tester, find.byKey(const ValueKey('difficulty-easy')));
    expect(find.bySemanticsLabel(_summary), findsOneWidget);
    expect(find.text(_best), findsNothing);
    semantics.dispose();
  });

  testWidgets('no best without an earlier result of the same difficulty', (
    tester,
  ) async {
    await _solve(
      tester,
      earlier: {
        'result|fake|2026-12-07|hard': _stored(60000, '2026-12-07'),
        'result|other|2026-12-07|easy': _stored(60000, '2026-12-07'),
      },
    );
    expect(find.text('You beat 1 of 1 rival'), findsOneWidget);
    expect(find.text(_best), findsNothing);
  });

  testWidgets('fits a 360dp phone with twice the text size', (tester) async {
    await pumpPhone(
      tester,
      prefs: {
        'seen|howto|lightsout': true,
        'result|lightsout|2026-12-08|easy':
            '{"moves":99,"elapsedMs":999000,"solvedOn":"2026-12-08"}',
      },
      puzzles: const [LightsOutView()],
      textScale: 2,
    );
    await openDifficulty(tester, 'lightsout');
    await tapAndSettle(tester, find.byKey(const ValueKey('difficulty-easy')));
    expect(find.text('You beat 0 of 5 rivals'), findsOneWidget);
    expect(find.textContaining('Just ahead of you: '), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
