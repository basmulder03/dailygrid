/// The screens of a grid puzzle, run once for each of them.
library;

import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/grid.dart';
import 'package:dailygrid/core/grid_rules.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/data/app_model.dart';
import 'package:dailygrid/l10n/gen/app_localizations.dart';
import 'package:dailygrid/l10n/gen/app_localizations_en.dart';
import 'package:dailygrid/ui/puzzle_names.dart';
import 'package:dailygrid/ui/puzzle_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'pump.dart';

void gridWidgetTests(
  PuzzleView<Object?, Object?> view,
  PuzzleKind<Object?, GridMove> kind, {
  required Difficulty difficulty,
}) {
  final button = find.byKey(ValueKey('difficulty-${difficulty.name}'));
  Finder cell(int i) => find.byKey(ValueKey('cell-$i'));
  Finder keyFor(int value) => find.byKey(ValueKey('key-$value'));
  // Takuzu has no keys: its cells are tapped round to the symbol.
  final tapOnly = kind.id == 'takuzu';
  final seen = <String, Object>{'seen|howto|${kind.id}': true};

  Future<AppModel> pump(
    WidgetTester tester, {
    Map<String, Object>? prefs,
    double width = 360,
  }) => pumpPhone(tester, prefs: prefs ?? seen, width: width, puzzles: [view]);

  /// Opens today's puzzle, waiting for the real isolate that makes it.
  Future<GridRules> open(WidgetTester tester, AppModel model) async {
    await openDifficulty(tester, kind.id);
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Making the puzzle...'), findsOneWidget);
    // The isolate answers in real time, and its answer arrives on a pump.
    for (var i = 0; i < 2000; i++) {
      if (model.dailies.ready(kind, model.today, difficulty) != null) break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    final daily = model.dailies.ready(kind, model.today, difficulty);
    await tester.pumpAndSettle();
    expect(find.text('Making the puzzle...'), findsNothing);
    return kind.rules(daily!.puzzle) as GridRules;
  }

  testWidgets('how to play opens first, with its example', (tester) async {
    final model = await pump(tester, prefs: {}, width: 320);
    expect(model.dailies.ready(kind, model.today, difficulty), isNull);
    await open(tester, model);
    final title = find.text(
      'How to play ${puzzleName(AppLocalizationsEn(), kind)}',
    );
    expect(title, findsOneWidget);
    expect(
      find.text(view.howTo(lookupAppLocalizations(const Locale('en'))).first),
      findsOneWidget,
    );
    expect(find.textContaining('20 s per mistake'), findsOneWidget);
    await tapAndSettle(tester, find.text('Got it'));
    expect(title, findsNothing);
    await tapAndSettle(tester, find.byTooltip('How to play'));
    expect(title, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a mistake, a hint, and solving to the scoreboard', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final model = await pump(tester);
    final rules = await open(tester, model);
    final empty = [
      for (var i = 0; i < rules.givens.length; i++)
        if (!rules.isGiven(i)) i,
    ];

    // Rules that defer mistakes count only an entry that breaks a rule.
    int wrongFor(int i) => rules.solution[i] == 1 ? 2 : 1;
    final target = empty.lastWhere(
      (i) =>
          !rules.deferred ||
          rules.clashes(List.of(rules.cells)..[i] = wrongFor(i), i).isNotEmpty,
    );

    // A tap alone, which may cycle the cell, counts nothing at once.
    await tapAndSettle(tester, cell(target));
    expect(find.text('Mistakes 0'), findsOneWidget);
    Future<void> enter(int value) async {
      if (!tapOnly) return tapAndSettle(tester, keyFor(value));
      await tapTo(tester, target, '${value - 1}');
      await tester.pumpAndSettle();
    }

    await enter(wrongFor(target));
    if (rules.deferred) await tester.pump(const Duration(milliseconds: 2500));
    expect(find.text('Mistakes 1'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(', mistake')), findsOneWidget);

    // With a wrong entry on the board, the hint explains that and fills nothing.
    await tapAndSettle(tester, find.byTooltip('Hint'));
    expect(find.text('Hints 1'), findsOneWidget);
    expect(find.text('Fill it in'), findsNothing);
    expect(find.bySemanticsLabel(RegExp(', hint, locked')), findsNothing);
    await tapAndSettle(tester, find.text('Got it'));
    expect(find.bySemanticsLabel(RegExp(', mistake')), findsOneWidget);
    await enter(rules.solution[target]);
    expect(find.bySemanticsLabel(RegExp(', mistake')), findsNothing);

    // Then the hint is counted when its explanation shows, and the cell is
    // filled in on request.
    await tapAndSettle(tester, find.byTooltip('Hint'));
    expect(find.text('Hints 2'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(', hint, locked')), findsNothing);
    expect(find.text('Fill it in'), findsOneWidget);
    await tapAndSettle(tester, find.text('Fill it in'));
    expect(find.text('Hints 2'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(', hint, locked')), findsOneWidget);

    for (final i in empty) {
      if (find.text('Solved!').evaluate().isNotEmpty) break;
      await tester.ensureVisible(cell(i));
      await tester.pump();
      await tester.tap(cell(i));
      await tester.pump();
      // A tap that cycles to the last right symbol has solved it already.
      if (find.text('Solved!').evaluate().isNotEmpty) break;
      if (tapOnly) {
        await tapTo(tester, i, '${rules.solution[i] - 1}');
        continue;
      }
      // The hinted cell is locked, so its keys are off.
      await tester.ensureVisible(keyFor(rules.solution[i]));
      await tester.pump();
      await tester.tap(keyFor(rules.solution[i]), warnIfMissed: false);
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.text('Solved!'), findsOneWidget);
    expect(find.text('Simulated rival'), findsNWidgets(kind.rivalCount));
    expect(find.textContaining('1 mistake, 2 hints'), findsOneWidget);
    final result = model.result(model.today, difficulty, kind: kind)!;
    expect(result.mistakes, 1);
    expect(result.hints, 2);
    expect(model.result(model.today, difficulty), isNull);
    semantics.dispose();
  });

  for (final brightness in Brightness.values) {
    testWidgets('fits 360x640 with large text, ${brightness.name}', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final model = await pump(tester, prefs: {});
      await open(tester, model);
      expect(
        find.text('How to play ${puzzleName(AppLocalizationsEn(), kind)}'),
        findsOneWidget,
      );
      await tapAndSettle(tester, find.text('Got it'));
      await tapAndSettle(tester, find.byTooltip('Hint'));
      await tapAndSettle(tester, find.byTooltip('Restart'));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the hardest grid fits too', (tester) async {
    final model = await pump(
      tester,
      prefs: {
        ...seen,
        ...unlockedTo(kind, Difficulty.hard, '${CalendarDate(2026, 12, 8)}'),
      },
    );
    final daily = await tester.runAsync(
      () => model.dailies.load(kind, model.today, Difficulty.hard),
    );
    expect(daily, isNotNull);
    await openDifficulty(tester, kind.id);
    await tapAndSettle(tester, find.byKey(const ValueKey('difficulty-hard')));
    expect(find.byTooltip('Hint'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
