import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_puzzle.dart';
import 'pump.dart';

const seen = {'seen|howto|fakebg': true};
const views = [FakeBackgroundView()];
final easy = find.byKey(const ValueKey('difficulty-easy'));

Future<void> open(WidgetTester tester) async {
  await openDifficulty(tester, 'fakebg');
  await tester.ensureVisible(easy);
  await tester.pumpAndSettle();
  await tester.tap(easy);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  testWidgets('a puzzle still being made shows a calm loading state', (
    tester,
  ) async {
    final done = Completer<Object?>();
    await pumpPhone(
      tester,
      prefs: seen,
      puzzles: views,
      generate: (_, _, _) => done.future,
    );
    await open(tester);
    expect(find.text('Making the puzzle...'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    done.complete('open');
    await tester.pumpAndSettle();
    expect(find.text('Making the puzzle...'), findsNothing);
    expect(find.text('finish'), findsWidgets);
  });

  testWidgets('a cached puzzle opens with no loading state', (tester) async {
    await pumpPhone(
      tester,
      prefs: {
        ...seen,
        'puzzle1|fakebg|v1|2026-12-08|easy': jsonEncode({
          'seed': 'dg1|fakebg|v1|2026-12-08|easy',
          'puzzle': 'open',
        }),
      },
      puzzles: views,
      generate: (_, _, _) => throw StateError('must not generate'),
    );
    await open(tester);
    expect(find.text('Making the puzzle...'), findsNothing);
    expect(find.text('finish'), findsWidgets);
  });

  testWidgets('a failure offers Try again', (tester) async {
    var calls = 0;
    final done = Completer<Object?>();
    await pumpPhone(
      tester,
      prefs: seen,
      puzzles: views,
      generate: (_, _, _) {
        calls++;
        return calls == 1
            ? Future<Object?>.error(StateError('no'))
            : done.future;
      },
    );
    await open(tester);
    expect(find.text('Try again'), findsOneWidget);
    expect(tester.takeException(), isNotNull);
    await tester.tap(find.text('Try again'));
    await tester.pump();
    expect(find.text('Making the puzzle...'), findsOneWidget);
    done.complete('open');
    await tester.pumpAndSettle();
    expect(find.text('finish'), findsWidgets);
    expect(calls, 2);
  });

  testWidgets('the app makes the coming puzzles at start', (tester) async {
    final calls = <String>[];
    await pumpPhone(
      tester,
      prefs: seen,
      puzzles: views,
      pregenerate: true,
      generate: (_, date, difficulty) async {
        calls.add('$date ${difficulty.name}');
        return 'open';
      },
    );
    await tester.pump();
    await tester.pump();
    expect(calls.first, '2026-12-08 easy');
    expect(calls.length, greaterThanOrEqualTo(3));
  });
}
