import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/crowns_kind.dart';
import 'package:dailygrid/core/grid_rules.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/l10n/gen/app_localizations.dart';
import 'package:dailygrid/ui/crowns_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'pump.dart';

final _release = crownsReleaseDate;
final _puzzle = Daily(crownsKind, _release, Difficulty.easy).puzzle;

CrownsRules _fresh() => CrownsRules(_puzzle);

Finder _cell(int i) => find.byKey(ValueKey('cell-$i'));

String _label(WidgetTester tester, int i) =>
    tester.getSemantics(_cell(i)).label;

Future<void> _pumpBoard(
  WidgetTester tester,
  GridRules rules, {
  double width = 360,
  double textScale = 1,
  List<MoveResult>? results,
}) async {
  tester.view.physicalSize = Size(width * 3, 2400);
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
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: const CrownsView().board(
                rules,
                (move) => results?.add(rules.apply(move)),
                (_) => true,
              ),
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

Future<Object?> _generate(
  PuzzleKind<Object?, Object?> kind,
  CalendarDate date,
  Difficulty difficulty,
) async => Daily(kind, date, difficulty).puzzle;

void main() {
  const size = 6;

  testWidgets('a tap cycles cross, crown and empty; the keys still work', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final rules = _fresh();
    final results = <MoveResult>[];
    await _pumpBoard(tester, rules, results: results);
    for (final (value, note) in [(0, 1), (1, 0), (0, 0)]) {
      await _tap(tester, _cell(7));
      expect((rules.cells[7], rules.notes[7]), (value, note));
    }
    expect(results, List.filled(3, MoveResult.applied));
    expect(_label(tester, 7), contains('empty'));

    await _tap(tester, find.byKey(const ValueKey('key-1')));
    expect(rules.cells[7], 1);
    expect(results, hasLength(4));
    expect(_label(tester, 7), isNot(contains('empty')));
    // Erase takes it off again.
    await _tap(tester, find.byKey(const ValueKey('key-0')));
    expect(rules.cells[7], 0);
    semantics.dispose();
  });

  testWidgets('an X is a pencil note that means no crown, never a mistake', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final rules = _fresh();
    final results = <MoveResult>[];
    await _pumpBoard(tester, rules, results: results);
    final target = _puzzle.solution.indexOf(1);
    await _tap(tester, _cell(target));
    // Even on the cell that does hold a crown, a note is just a note.
    expect(rules.cells[target], 0);
    expect(rules.notes[target], 1);
    expect(results, [MoveResult.applied]);
    expect(_label(tester, target), contains('no crown'));
    await _tap(tester, find.byTooltip('Notes'));
    expect(find.bySemanticsLabel('Mark no crown'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('key-1')));
    expect(rules.notes[target], 0);
    await _tap(tester, find.byKey(const ValueKey('key-1')));
    expect(rules.notes[target], 1);
    semantics.dispose();
  });

  testWidgets(
    'every region has a letter and a thick border; the rest is thin',
    (tester) async {
      final rules = _fresh();
      await _pumpBoard(tester, rules);
      final regions = _puzzle.regions;
      for (var r = 0; r < size; r++) {
        final letter = String.fromCharCode(65 + r);
        expect(find.byKey(ValueKey('region-$letter')), findsOneWidget);
        // In the first cell of its region, in the corner.
        expect(
          find.descendant(
            of: _cell(regions.indexOf(r)),
            matching: find.byKey(ValueKey('region-$letter')),
          ),
          findsOneWidget,
        );
      }
      expect(find.byKey(const ValueKey('region-G')), findsNothing);
      for (var cell = 0; cell < size * size; cell++) {
        final box = tester.widget<DecoratedBox>(
          find
              .descendant(of: _cell(cell), matching: find.byType(DecoratedBox))
              .first,
        );
        final border = (box.decoration as BoxDecoration).border! as Border;
        final column = cell % size;
        final row = cell ~/ size;
        final right = column == size - 1 || regions[cell] != regions[cell + 1];
        final bottom = row == size - 1 || regions[cell] != regions[cell + size];
        expect(
          border.right.width,
          right ? 3 : lessThan(1),
          reason: 'cell $cell',
        );
        expect(
          border.bottom.width,
          bottom ? 3 : lessThan(1),
          reason: 'cell $cell',
        );
      }
    },
  );

  testWidgets(
    'crowns that break a rule are a mistake, shown as one; a hint names one',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final rules = _fresh();
      final results = <MoveResult>[];
      await _pumpBoard(tester, rules, results: results);
      final wrong = _puzzle.solution.indexOf(0);
      await _tap(tester, _cell(wrong));
      await _tap(tester, find.byKey(const ValueKey('key-1')));
      // Alone it breaks no rule, so it is neither counted nor marked.
      expect(rules.settle(), isFalse);
      expect(_label(tester, wrong), isNot(contains('mistake')));
      // A second one in the same row does.
      final other = _puzzle.solution.indexOf(0, wrong + 1);
      expect(other ~/ size, wrong ~/ size);
      await _tap(tester, _cell(other));
      await _tap(tester, find.byKey(const ValueKey('key-1')));
      // A tap's cross and the key's crown, twice.
      expect(results, List.filled(4, MoveResult.applied));
      expect(rules.settle(), isTrue);
      await _pumpBoard(tester, rules, results: results);
      expect(_label(tester, other), contains('mistake'));
      await _tap(tester, find.byTooltip('Hint'));
      expect(results.last, MoveResult.hint);
      expect(find.textContaining('Crown in row'), findsOneWidget);
      semantics.dispose();
    },
  );

  for (final (width, scale) in [(360.0, 2.0), (320.0, 2.0), (1024.0, 1.0)]) {
    for (final difficulty in Difficulty.values) {
      testWidgets('${difficulty.name} board fits at ${width.round()} dp and '
          '${scale}x text', (tester) async {
        final puzzle = Daily(crownsKind, _release, difficulty).puzzle;
        await _pumpBoard(
          tester,
          CrownsRules(puzzle),
          width: width,
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        final n = puzzle.size;
        final first = tester.getRect(_cell(0));
        final last = tester.getRect(_cell(n * n - 1));
        expect(first.width, greaterThan(24));
        expect(last.right - first.left, lessThanOrEqualTo(420));
        expect(last.right, lessThanOrEqualTo(width + 0.01));
        // Square cells, so the board is square.
        expect(first.width, closeTo(first.height, 0.5));
        const tips = ['Notes', 'Hint'];
        for (final tip in tips) {
          expect(find.byTooltip(tip), findsOneWidget);
        }
      });
    }
  }

  testWidgets(
    'the game screen at 360 dp and 2x text: one action row, no overflow',
    (tester) async {
      for (final dark in [false, true]) {
        tester.platformDispatcher.platformBrightnessTestValue = dark
            ? Brightness.dark
            : Brightness.light;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        await pumpPhone(
          tester,
          textScale: 2,
          prefs: {'seen|howto|crowns': true},
          clock: () => DateTime(2026, 12, 12, 12),
          puzzles: const [CrownsView()],
          generate: _generate,
        );
        await openDifficulty(tester, 'crowns');
        await tapAndSettle(
          tester,
          find.byKey(const ValueKey('difficulty-easy')),
        );
        expect(find.byType(AppBar), findsOneWidget);
        const tips = ['Notes', 'Hint', 'Undo', 'Restart', 'Puzzle settings'];
        final buttons = [for (final tip in tips) find.byTooltip(tip)];
        await tester.ensureVisible(buttons.last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final ys = {for (final b in buttons) tester.getCenter(b).dy};
        expect(ys, hasLength(1), reason: 'one row: $ys');
        for (final b in buttons) {
          final box = tester.getRect(b);
          expect(box.left, greaterThanOrEqualTo(0));
          expect(box.right, lessThanOrEqualTo(360.01));
        }
        // The board is inside the screen, too.
        final board = tester
            .getRect(_cell(0))
            .expandToInclude(tester.getRect(_cell(size * size - 1)));
        expect(board.left, greaterThanOrEqualTo(0));
        expect(board.right, lessThanOrEqualTo(360.01));
        await tester.pumpWidget(const SizedBox());
      }
    },
  );
}
