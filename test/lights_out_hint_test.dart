import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/lights_out.dart';
import 'package:dailygrid/core/lights_out_kind.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/data/app_model.dart';
import 'package:dailygrid/data/game_session.dart';
import 'package:dailygrid/data/progress_store.dart';
import 'package:dailygrid/l10n/gen/app_localizations_en.dart';
import 'package:dailygrid/ui/share_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pump.dart';

const _date = CalendarDate(2026, 12, 8);

void main() {
  setUpAll(initializeDateFormatting);

  late AppModel model;

  GameSession<Object?, Object?> open() => GameSession<Object?, Object?>(
    model,
    Daily(lightsOutKind, _date, Difficulty.hard),
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    model = AppModel(
      ProgressStore(await SharedPreferences.getInstance()),
      clock: () => DateTime(2026, 12, 8, 12),
    );
  });

  int boardOf(GameSession<Object?, Object?> s) => s.board as int;

  test('the hint is on a shortest solution of the current board', () {
    final s = open();
    for (final cell in [0, 7, 7, 13, 24, 3]) {
      s.press(cell);
      final before = boardOf(s);
      s.showHint();
      expect(boardOf(s), before);
      final after = before ^ toggleMask(s.openHint!.cell);
      expect(
        bitCount(minimalPresses(after)!),
        bitCount(minimalPresses(before)!) - 1,
      );
      s.closeHint();
      expect(boardOf(s), before);
    }
  });

  test('a hint costs 2 moves, kept by reload, undo, restart and result', () {
    var s = open();
    s.press(0);
    s.showHint();
    expect((s.moves, s.hints), (3, 1));
    s.fillHint();
    expect((s.moves, s.hints), (4, 1));
    s.undo();
    s.restart();
    expect((s.moves, s.hints), (5, 1));
    s.dispose();
    s = open();
    expect((s.moves, s.hints), (5, 1));
    s.showHint();
    s.fillHint();
    while (!s.solved) {
      s.press(cellsOf(minimalPresses(boardOf(s))!).first);
    }
    final result = s.result!;
    final optimum = (s.daily.puzzle as LightsOutPuzzle).optimum;
    expect((result.moves, result.hints), (5 + 3 + optimum - 1, 2));
    expect(result.mistakes, isNull);
    final you = RivalResult(name: 'You', moves: result.moves, timeMs: 0);
    expect(
      result.rivalsBeaten,
      s.daily
          .rivals()
          .where((r) => Ranking.movesThenTime.compare(you, r) < 0)
          .length,
    );
    expect(
      shareText(
        l10n: AppLocalizationsEn(),
        title: 'Lights Out',
        date: _date,
        difficulty: Difficulty.hard,
        result: result,
      ),
      contains('\n${result.moves} moves\n'),
    );
    expect(open().moves, result.moves);
    s.replay();
    expect((s.moves, s.hints), (0, 0));
  });

  testWidgets('the hint button shows a panel that fills in or closes', (
    tester,
  ) async {
    await pumpPhone(tester, prefs: {'seen|howto|lightsout': true});
    await openDifficulty(tester, 'lightsout');
    await tapAndSettle(tester, find.byKey(const ValueKey('difficulty-easy')));
    final target = find.bySemanticsLabel(RegExp('hint target'));
    final semantics = tester.ensureSemantics();
    await tapAndSettle(tester, find.byTooltip('Hint'));
    expect(find.text('Moves 2'), findsOneWidget);
    expect(target, findsOneWidget);
    await tapAndSettle(tester, find.text('Close'));
    expect(find.text('Moves 2'), findsOneWidget);
    expect(target, findsNothing);
    await tapAndSettle(tester, find.byTooltip('Hint'));
    await tapAndSettle(tester, find.text('Fill it in'));
    expect(find.text('Moves 5'), findsOneWidget);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });
}
