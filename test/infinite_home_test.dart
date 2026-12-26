import 'package:dailygrid/data/app_model.dart';
import 'package:dailygrid/l10n/gen/app_localizations.dart';
import 'package:dailygrid/ui/game_actions.dart';
import 'package:dailygrid/ui/puzzles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'pump.dart';

final _l10n = lookupAppLocalizations(const Locale('en'));

const _daily = {
  'result|sudoku|2026-12-07|easy':
      '{"moves":1,"elapsedMs":1,"solvedOn":"2026-12-07"}',
  'game|takuzu|2026-12-08|hard':
      '{"board":[],"moves":1,"elapsedMs":1,"history":[]}',
};

/// The app on the 8th, with the how-to of every puzzle seen and [prefs] stored.
Future<AppModel> pumpApp(
  WidgetTester tester, {
  Map<String, Object> prefs = const {},
}) => pumpPhone(
  tester,
  textScale: 2,
  prefs: {
    for (final view in puzzleViews) 'seen|howto|${view.kind.id}': true,
    ...prefs,
  },
  // No isolate: it would not finish in a widget test.
  infiniteGenerate: (engine, seed, difficulty) async =>
      engine.generate(seed, difficulty),
);

Future<void> openInfinite(WidgetTester tester) =>
    tapAndSettle(tester, find.byKey(const ValueKey('infinite-entry')));

Future<void> leaveGame(WidgetTester tester) async {
  await tester.pageBack();
  await tester.pumpAndSettle();
}

/// Solves by filling in one hint after another.
Future<void> solve(WidgetTester tester) async {
  final actions = find.byType(GameActions);
  for (var i = 0; i < 200 && actions.evaluate().isNotEmpty; i++) {
    tester.widget<GameActions>(actions).onHint!();
    await tester.pump();
    tester.widget<GameActions>(actions).onFillHint!();
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the home entry opens the infinite screen', (tester) async {
    await pumpApp(tester);
    await openInfinite(tester);
    expect(find.text(_l10n.infiniteSolved(0)), findsOneWidget);
    expect(find.byKey(const ValueKey('infinite-surprise')), findsOneWidget);
    for (final view in puzzleViews) {
      expect(find.byKey(ValueKey('infinite-${view.kind.id}')), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  for (final view in puzzleViews) {
    testWidgets('${view.kind.id} opens playable from the infinite screen', (
      tester,
    ) async {
      await pumpApp(tester);
      await openInfinite(tester);
      await tapAndSettle(
        tester,
        find.byKey(ValueKey('infinite-${view.kind.id}')),
      );
      expect(find.byType(GameActions), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('surprise me opens one of the types', (tester) async {
    await pumpApp(tester);
    await openInfinite(tester);
    await tapAndSettle(tester, find.byKey(const ValueKey('infinite-surprise')));
    expect(find.byType(GameActions), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a left unfinished puzzle shows a marker and Continue', (
    tester,
  ) async {
    await pumpApp(tester);
    await openInfinite(tester);
    await tapAndSettle(tester, find.byKey(const ValueKey('infinite-sudoku')));
    await leaveGame(tester);

    final sudoku = find.byKey(const ValueKey('infinite-sudoku'));
    expect(
      find.byKey(const ValueKey('infinite-marker-sudoku')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: sudoku, matching: find.text(_l10n.tileContinue)),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('infinite-marker-lightsout')),
      findsNothing,
    );
  });

  testWidgets('a solved puzzle drops its marker and counts once', (
    tester,
  ) async {
    await pumpApp(tester);
    await openInfinite(tester);
    await tapAndSettle(tester, find.byKey(const ValueKey('infinite-sudoku')));
    await solve(tester);
    expect(find.text(_l10n.solved), findsOneWidget);
    await leaveGame(tester);

    expect(find.text(_l10n.infiniteSolved(1)), findsOneWidget);
    expect(find.byKey(const ValueKey('infinite-marker-sudoku')), findsNothing);
  });

  testWidgets('infinite play leaves the daily data as it was', (tester) async {
    final model = await pumpApp(tester, prefs: _daily);
    await openInfinite(tester);
    await tapAndSettle(
      tester,
      find.byKey(const ValueKey('infinite-lightsout')),
    );
    await leaveGame(tester);

    final prefs = model.store.prefs;
    for (final entry in _daily.entries) {
      expect(prefs.getString(entry.key), entry.value);
    }
    expect(
      prefs.getKeys().where((k) => k.contains('|2026-')),
      unorderedEquals(_daily.keys),
    );
  });
}
