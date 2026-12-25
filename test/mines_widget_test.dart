import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/grid.dart';
import 'package:dailygrid/core/hint.dart';
import 'package:dailygrid/core/mines.dart';
import 'package:dailygrid/core/mines_kind.dart';
import 'package:dailygrid/core/mines_solver.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/data/app_model.dart';
import 'package:dailygrid/data/game_session.dart';
import 'package:dailygrid/data/progress_store.dart';
import 'package:dailygrid/l10n/gen/app_localizations.dart';
import 'package:dailygrid/ui/game_actions.dart';
import 'package:dailygrid/ui/hint_panel.dart';
import 'package:dailygrid/ui/mines_board.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _puzzle = const MinesV1().generate('mines-widget', Difficulty.easy);
final _mine = _puzzle.mines.indexOf(1);

/// A day Mines exists on.
const _day = CalendarDate(2026, 12, 10);

Finder _cell(int i) => find.byKey(ValueKey('cell-$i'));

String _label(WidgetTester tester, int i) =>
    tester.getSemantics(_cell(i)).label;

Future<void> _pumpBoard(
  WidgetTester tester,
  MinesRules rules, {
  double textScale = 1,
  List<MoveResult>? results,
}) async {
  tester.view.physicalSize = const Size(360 * 3, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SingleChildScrollView(
          child: GameActions(
            canUndo: true,
            onUndo: () {},
            onRestart: () {},
            onSettings: () {},
            child: MinesBoard(
              rules: rules,
              onMove: (move) {
                final result = rules.apply(move);
                results?.add(result);
              },
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pump();
}

/// A started game of Mines on [_day], as the game screen plays it.
Future<GameSession<MinesPuzzle, GridMove>> _startSession() async {
  SharedPreferences.setMockInitialValues({});
  final model = AppModel(
    ProgressStore(await SharedPreferences.getInstance()),
    clock: () => DateTime(2026, 12, 12, 12),
  );
  return GameSession<MinesPuzzle, GridMove>(
    model,
    Daily(minesKind, _day, Difficulty.easy),
  )..resume();
}

/// The board with the action row the game screen gives it, so the hint
/// buttons and panel act on [session].
Future<void> _pumpSession(
  WidgetTester tester,
  GameSession<MinesPuzzle, GridMove> session, {
  double textScale = 1,
}) async {
  tester.view.physicalSize = const Size(360 * 3, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SingleChildScrollView(
          child: ListenableBuilder(
            listenable: session,
            builder: (context, _) => GameActions(
              canUndo: session.canUndo,
              onUndo: session.undo,
              onRestart: session.restart,
              onSettings: () {},
              openHint: session.openHint,
              onHint: minesKind.explainsHints ? session.showHint : null,
              onFillHint: session.fillHint,
              onCloseHint: session.closeHint,
              child: MinesBoard(
                rules: session.rules as MinesRules,
                onMove: session.press,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'the opening is shown and a tap opens a cell as the engine does',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final rules = MinesRules(_puzzle);
      await _pumpBoard(tester, rules);
      expect(rules.view, _puzzle.opening());
      expect(_label(tester, _puzzle.start), endsWith('empty'));
      final move = const MinesV1().solve(_puzzle)!.first;
      expect(_label(tester, move.cell), endsWith('hidden'));
      await _tap(tester, _cell(move.cell));
      final expected = _puzzle.opening();
      openMines(expected, _puzzle.mines, _puzzle.width, move.cell);
      expect(rules.view, expected);
      expect(_label(tester, move.cell), isNot(endsWith('hidden')));
      semantics.dispose();
    },
  );

  testWidgets('a short hold flags and unflags without opening', (tester) async {
    final semantics = tester.ensureSemantics();
    final haptics = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final rules = MinesRules(_puzzle);
    final results = <MoveResult>[];
    await _pumpBoard(tester, rules, results: results);
    expect(find.byTooltip('Flag mode'), findsNothing);
    for (final flagged in [true, false]) {
      final gesture = await tester.startGesture(tester.getCenter(_cell(_mine)));
      await tester.pump(const Duration(milliseconds: 350));
      // Already done while the finger is still down.
      expect(rules.isFlagged(_mine), flagged);
      await gesture.up();
      await tester.pump();
      expect(rules.isFlagged(_mine), flagged);
      expect(rules.view[_mine], minesHidden);
    }
    expect(results, [MoveResult.applied, MoveResult.applied]);
    expect(haptics, hasLength(2));
    semantics.dispose();
  });

  testWidgets('a tap on a flagged cell does nothing', (tester) async {
    final rules = MinesRules(_puzzle)..apply(GridMove.note(_mine, 1));
    final results = <MoveResult>[];
    await _pumpBoard(tester, rules, results: results);
    await _tap(tester, _cell(_mine));
    expect(results, isEmpty);
    expect(rules.isFlagged(_mine), isTrue);
  });

  testWidgets('a press with a little drift still opens', (tester) async {
    final rules = MinesRules(_puzzle);
    await _pumpBoard(tester, rules);
    final move = const MinesV1().solve(_puzzle)!.first;
    final gesture = await tester.startGesture(
      tester.getCenter(_cell(move.cell)),
    );
    await tester.pump(const Duration(milliseconds: 150));
    await gesture.moveBy(const Offset(6, 10));
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.up();
    await tester.pump();
    expect(rules.view[move.cell], isNot(minesHidden));
  });

  testWidgets('a screen reader can flag and unflag', (tester) async {
    final semantics = tester.ensureSemantics();
    final rules = MinesRules(_puzzle);
    await _pumpBoard(tester, rules);
    for (final hint in ['flag', 'remove flag']) {
      final node = tester.getSemantics(_cell(_mine));
      expect(
        node,
        matchesSemantics(
          label: node.label,
          isButton: true,
          hasTapAction: hint == 'flag',
          hasLongPressAction: true,
          onLongPressHint: hint,
        ),
      );
      tester.semantics.longPress(find.semantics.byLabel(node.label));
      await tester.pump();
      expect(rules.isFlagged(_mine), hint == 'flag');
    }
    semantics.dispose();
  });

  testWidgets('opening a mine is one mistake and the game goes on to a win', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final rules = MinesRules(_puzzle);
    final results = <MoveResult>[];
    await _pumpBoard(tester, rules, results: results);
    await _tap(tester, _cell(_mine));
    expect(results, [MoveResult.mistake]);
    expect(_label(tester, _mine), endsWith('mine, mistake'));
    // Not counted again, even after a restart.
    rules.restart();
    expect(rules.view, _puzzle.opening());
    expect(rules.apply(GridMove.enter(_mine, 1)), MoveResult.applied);
    for (final move in const MinesV1().solve(_puzzle)!) {
      expect(rules.solved, isFalse);
      if (rules.view[move.cell] == minesHidden) {
        await _tap(tester, _cell(move.cell));
      }
    }
    expect(rules.solved, isTrue);
    semantics.dispose();
  });

  testWidgets('a restored game is drawn', (tester) async {
    final semantics = tester.ensureSemantics();
    final rules = MinesRules(_puzzle)..apply(GridMove.note(_mine, 1));
    final restored = MinesRules(_puzzle)..restore(rules.encode());
    await _pumpBoard(tester, restored);
    expect(_label(tester, _mine), endsWith('flagged'));
    semantics.dispose();
  });

  testWidgets('at 360 dp and 2x text nothing overflows, actions on one line', (
    tester,
  ) async {
    final hard = const MinesV1().generate('mines-widget', Difficulty.hard);
    await _pumpBoard(tester, MinesRules(hard), textScale: 2);
    expect(tester.takeException(), isNull);
    final buttons = find.byType(IconButton);
    expect(buttons, findsNWidgets(3));
    final tops = {
      for (var i = 0; i < 3; i++) tester.getTopLeft(buttons.at(i)).dy,
    };
    expect(tops, hasLength(1));
    expect(tester.getRect(buttons.last).right, lessThanOrEqualTo(360));
  });

  testWidgets('Hint shows the panel and marks the cell, and changes no cell', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final session = await _startSession();
    final rules = session.rules as MinesRules;
    await _pumpSession(tester, session);
    final before = List<int>.of(rules.view);
    await _tap(tester, find.byTooltip('Hint'));
    final hint = session.openHint!;
    expect(hint.kind, HintKind.place);
    expect(find.byType(HintPanel), findsOneWidget);
    expect(session.hints, 1);
    expect(rules.view, before);
    expect(rules.isHinted(hint.cell), isFalse);
    expect(_label(tester, hint.cell), contains('hint target'));
    semantics.dispose();
  });

  testWidgets('Fill it in applies the hint and locks its cell', (tester) async {
    final semantics = tester.ensureSemantics();
    final session = await _startSession();
    final rules = session.rules as MinesRules;
    await _pumpSession(tester, session);
    await _tap(tester, find.byTooltip('Hint'));
    final hint = session.openHint!;
    await _tap(tester, find.text('Fill it in'));
    expect(session.openHint, isNull);
    expect(find.byType(HintPanel), findsNothing);
    if (hint.value == 1) {
      expect(rules.isFlagged(hint.cell), isTrue);
    } else {
      expect(rules.view[hint.cell], isNot(minesHidden));
    }
    expect(rules.isHinted(hint.cell), isTrue);
    expect(session.hints, 1);
    expect(_label(tester, hint.cell), contains('hint, locked'));
    semantics.dispose();
  });

  testWidgets('Close dismisses the panel and leaves the board as it was', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final session = await _startSession();
    final rules = session.rules as MinesRules;
    await _pumpSession(tester, session);
    await _tap(tester, find.byTooltip('Hint'));
    final hint = session.openHint!;
    final before = List<int>.of(rules.view);
    await _tap(tester, find.text('Close'));
    expect(session.openHint, isNull);
    expect(find.byType(HintPanel), findsNothing);
    expect(rules.view, before);
    expect(rules.isFlagged(hint.cell), isFalse);
    expect(rules.isHinted(hint.cell), isFalse);
    // Closing keeps the count.
    expect(session.hints, 1);
    expect(_label(tester, hint.cell), isNot(contains('hint target')));
    semantics.dispose();
  });

  testWidgets('the hint panel fits at 360 dp and 2x text, no overflow', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final session = await _startSession();
    await _pumpSession(tester, session, textScale: 2);
    await tester.ensureVisible(find.byTooltip('Hint'));
    await _tap(tester, find.byTooltip('Hint'));
    expect(tester.takeException(), isNull);
    final panel = tester.getRect(find.byType(HintPanel));
    expect(panel.left, greaterThanOrEqualTo(0));
    expect(panel.right, lessThanOrEqualTo(360.01));
    for (final text in ['Fill it in', 'Close']) {
      final button = tester.getRect(find.text(text));
      expect(button.left, greaterThanOrEqualTo(0), reason: text);
      expect(button.right, lessThanOrEqualTo(360.01), reason: text);
    }
    semantics.dispose();
  });
}
