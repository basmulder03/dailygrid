import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/mines_kind.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/data/solved_game.dart';
import 'package:dailygrid/l10n/gen/app_localizations.dart';
import 'package:dailygrid/ui/game_screen.dart';
import 'package:dailygrid/ui/how_to.dart';
import 'package:dailygrid/ui/mines_view.dart';
import 'package:dailygrid/ui/puzzles.dart';
import 'package:dailygrid/ui/read_only_board.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'pump.dart';

const _view = MinesView();

/// A day Mines exists on.
const _day = CalendarDate(2026, 12, 10);

void main() {
  testWidgets('how-to opens with the rules and the example', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showHowTo(context, _view),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tapAndSettle(tester, find.text('open'));
    expect(find.text('How to play Mines'), findsOneWidget);
    expect(find.textContaining('Undo only takes back flags'), findsOneWidget);
    expect(find.textContaining('one mistake, and the game'), findsOneWidget);
    expect(find.textContaining('never need to guess'), findsOneWidget);
    expect(find.text('Where is the mine?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the read-only board is solved, has no controls, ignores taps', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final rules =
        solvedRules(Daily(minesKind, _day, Difficulty.easy)) as MinesRules;
    expect(rules.solved, isTrue);
    final before = List.of(rules.view);
    final mine = rules.puzzle.mines.indexOf(1);
    final cell = find.byKey(ValueKey('cell-$mine'));
    // Without the ReadOnlyBoard around it: the board itself takes no input.
    for (final wrapped in [false, true]) {
      final board = _view.readOnlyBoard(rules);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: wrapped ? ReadOnlyBoard(child: board) : board),
        ),
      );
      await tester.tap(cell, warnIfMissed: false);
      await tester.longPress(cell, warnIfMissed: false);
      await tester.pump();
      expect(rules.view, before);
      expect(rules.isFlagged(mine), isFalse);
    }
    expect(find.byType(IconButton), findsNothing);
    expect(find.textContaining('Mines left'), findsNothing);
    semantics.dispose();
  });

  testWidgets('one action row and a hint, no overflow at 360 dp, 2x', (
    tester,
  ) async {
    final model = await pumpPhone(tester, textScale: 2, puzzles: const []);
    model.store.markHowToSeen(minesKind);
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(
          MaterialPageRoute<void>(
            builder: (_) => GameScreen(
              model: model,
              view: _view,
              daily: Daily(minesKind, _day, Difficulty.hard),
            ),
          ),
        );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final tops = <double>{};
    for (final tooltip in ['Flag mode', 'Hint', 'Undo', 'Restart']) {
      final button = find.byTooltip(tooltip);
      expect(button, findsOneWidget);
      tops.add(tester.getCenter(button).dy);
      expect(tester.getRect(button).right, lessThanOrEqualTo(360));
    }
    expect(tops, hasLength(1));
    // The hint counts when shown; closing or restarting keeps the count.
    await tapAndSettle(tester, find.byTooltip('Hint'));
    expect(tester.takeException(), isNull);
    expect(find.text('Hints 1'), findsOneWidget);
    expect(find.text('Fill it in'), findsOneWidget);
    await tapAndSettle(tester, find.text('Close'));
    expect(find.text('Fill it in'), findsNothing);
    await tapAndSettle(tester, find.byTooltip('Restart'));
    expect(find.text('Hints 1'), findsOneWidget);
    await tapAndSettle(tester, find.byTooltip('Hint'));
    await tapAndSettle(tester, find.text('Fill it in'));
    expect(find.text('Hints 2'), findsOneWidget);
    expect(tester.takeException(), isNull);
    // Leave the screen so its timer stops.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Mines is on home', (tester) async {
    expect(puzzleViews.whereType<MinesView>(), hasLength(1));
    await pumpPhone(tester, height: 2000);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tile-mines')), findsOneWidget);
  });
}
