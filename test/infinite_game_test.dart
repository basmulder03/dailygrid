import 'package:dailygrid/data/app_model.dart';
import 'package:dailygrid/data/infinite_loader.dart';
import 'package:dailygrid/data/infinite_store.dart';
import 'package:dailygrid/data/progress_store.dart';
import 'package:dailygrid/l10n/gen/app_localizations.dart';
import 'package:dailygrid/ui/format.dart';
import 'package:dailygrid/ui/game_actions.dart';
import 'package:dailygrid/ui/infinite_game_screen.dart';
import 'package:dailygrid/ui/puzzle_names.dart';
import 'package:dailygrid/ui/puzzle_view.dart';
import 'package:dailygrid/ui/puzzles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pump.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));
  late SharedPreferences prefs;
  late InfiniteStore store;
  const daily = 'result|sudoku|2026-12-07|easy';

  Future<void> pump(
    WidgetTester tester,
    PuzzleView<Object?, Object?> view, {
    bool surprise = false,
  }) async {
    SharedPreferences.setMockInitialValues({
      for (final view in puzzleViews) 'seen|howto|${view.kind.id}': true,
      daily: 'kept',
    });
    prefs = await SharedPreferences.getInstance();
    store = InfiniteStore(prefs);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: InfiniteGameScreen(
          model: AppModel(
            ProgressStore(prefs),
            clock: () => DateTime(2026, 12, 8, 12),
          ),
          view: view,
          surprise: surprise,
          // No isolate: it would not finish in a widget test.
          loader: InfiniteLoader(
            store,
            generate: (engine, seed, difficulty) async =>
                engine.generate(seed, difficulty),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  void expectTitle(PuzzleView<Object?, Object?> view) => expect(
    find.text(
      l10n.puzzleTitle(
        puzzleName(l10n, view.kind),
        difficultyName(l10n, store.resume(view.kind)!.difficulty),
      ),
    ),
    findsOneWidget,
  );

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

  for (final view in puzzleViews) {
    testWidgets('${view.kind.id}: open, solve and go on', (tester) async {
      await pump(tester, view);
      expectTitle(view);
      final first = store.resume(view.kind)!.seed;

      await solve(tester);
      expect(find.text(l10n.solved), findsOneWidget);
      expect(find.text(l10n.infiniteSolved(1)), findsOneWidget);
      expect(find.text(l10n.share), findsNothing);
      expect(find.text(l10n.scoreboard), findsNothing);

      await tapAndSettle(tester, find.text(l10n.infiniteNext));
      expectTitle(view);
      expect(find.byType(GameActions), findsOneWidget);
      expect(store.resume(view.kind)!.seed, isNot(first));
      // Nothing of the daily data is written or changed.
      expect(prefs.getString(daily), 'kept');
      expect(prefs.getKeys().where((k) => k.contains('|2026-')), [daily]);
    });
  }

  testWidgets('surprise goes on with one of the kinds', (tester) async {
    await pump(tester, puzzleViews.first, surprise: true);
    await solve(tester);
    await tapAndSettle(tester, find.text(l10n.infiniteNext));
    expect(find.byType(GameActions), findsOneWidget);
  });
}
