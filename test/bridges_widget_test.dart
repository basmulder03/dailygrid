import 'package:dailygrid/core/bridges.dart';
import 'package:dailygrid/core/bridges_kind.dart';
import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/l10n/gen/app_localizations.dart';
import 'package:dailygrid/ui/bridges_view.dart';
import 'package:dailygrid/ui/read_only_board.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'pump.dart';

const _day = CalendarDate(2026, 12, 12);
final _puzzle = Daily(bridgesKind, _day, Difficulty.easy).puzzle;
final _map = _puzzle.map;

Finder _edge(int e) => find.byKey(ValueKey('edge-$e'));
Finder _island(int i) => find.byKey(ValueKey('island-$i'));
final _sea = find.byKey(const ValueKey('bridges-sea'));

Future<Object?> _generate(
  PuzzleKind<Object?, Object?> kind,
  CalendarDate date,
  Difficulty difficulty,
) async => Daily(kind, date, difficulty).puzzle;

/// A line in the solution that nothing crosses, so its middle is only its own.
final _line = Iterable<int>.generate(
  _map.edges.length,
).firstWhere((e) => _puzzle.solution[e] > 0 && _map.crossing[e].isEmpty);

/// Opens today's easy Bridges on a 360 dp phone with 2x text.
Future<void> _open(
  WidgetTester tester, {
  Map<String, Object> prefs = const {'seen|howto|bridges': true},
}) async {
  await pumpPhone(
    tester,
    textScale: 2,
    prefs: prefs,
    clock: () => DateTime(2026, 12, 12, 12),
    puzzles: const [BridgesView()],
    generate: _generate,
  );
  await openDifficulty(tester, 'bridges');
  await tapAndSettle(tester, find.byKey(const ValueKey('difficulty-easy')));
}

Future<BridgesRules> _pumpBoard(
  WidgetTester tester, {
  double width = 360,
  Difficulty difficulty = Difficulty.easy,
  bool dim = true,
}) async {
  tester.view.physicalSize = Size(width * 3, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final puzzle = Daily(bridgesKind, _day, difficulty).puzzle;
  final rules = BridgesRules(puzzle);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: const BridgesView().board(rules, rules.apply, (_) => dim),
            ),
          ),
        ),
      ),
    ),
  );
  return rules;
}

String _label(WidgetTester tester, Finder finder) =>
    tester.getSemantics(finder).label;

void main() {
  testWidgets('a tap between islands cycles one, two, none', (tester) async {
    await _open(tester);
    await tester.ensureVisible(_sea);
    await tester.pumpAndSettle();
    final semantics = tester.ensureSemantics();
    await tester.pump();
    for (final count in [1, 2, 0, 1]) {
      await tester.tapAt(tester.getCenter(_edge(_line)));
      await tester.pumpAndSettle();
      expect(_label(tester, _edge(_line)), contains('bridges $count'));
    }
    expect(find.text('Moves 4'), findsNothing);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('cycling one, two, none within a second is free; a line that '
      'breaks a rule counts after 2.5 seconds', (tester) async {
    await _open(tester);
    await tester.ensureVisible(_sea);
    await tester.pumpAndSettle();
    final e = Iterable<int>.generate(_map.edges.length).firstWhere(
      (e) =>
          _map.crossing[e].isEmpty &&
          (_map.numbers[_map.edges[e].$1] == 1 ||
              _map.numbers[_map.edges[e].$2] == 1),
    );
    Future<void> tap() async {
      await tester.tapAt(tester.getCenter(_edge(e)));
      await tester.pump(const Duration(milliseconds: 300));
    }

    for (var i = 0; i < 3; i++) {
      await tap();
    }
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Mistakes 0'), findsOneWidget);
    await tap();
    await tester.tapAt(tester.getCenter(_edge(e)));
    await tester.pump(const Duration(milliseconds: 2400));
    expect(find.text('Mistakes 0'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Mistakes 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tap well beside the line still hits it; on an island none', (
    tester,
  ) async {
    final rules = await _pumpBoard(tester);
    final cell = tester.getSize(_sea).width / _map.size;
    final beside = _map.horizontal(_line)
        ? Offset(0, cell * 0.4)
        : Offset(cell * 0.4, 0);
    await tester.tapAt(tester.getCenter(_island(_map.edges[_line].$1)));
    await tester.pump();
    expect(rules.bridges.every((n) => n == 0), isTrue);
    await tester.tapAt(tester.getCenter(_edge(_line)) + beside);
    await tester.pump();
    expect(rules.bridges.where((n) => n > 0), hasLength(1));
  });

  testWidgets('a drag from an island adds a bridge, up to two, and the page '
      'does not scroll', (tester) async {
    await _open(tester);
    await tester.ensureVisible(_sea);
    await tester.pumpAndSettle();
    final semantics = tester.ensureSemantics();
    await tester.pump();
    // Both directions, along a line of each kind.
    for (final across in [true, false]) {
      final e = Iterable<int>.generate(_map.edges.length).firstWhere(
        (e) =>
            _map.horizontal(e) == across &&
            _map.crossing[e].isEmpty &&
            _puzzle.solution[e] > 0,
      );
      final (a, b) = _map.edges[e];
      for (final (from, to, count) in [(a, b, 1), (b, a, 2), (a, b, 2)]) {
        final start = tester.getCenter(_island(from));
        final way = tester.getCenter(_island(to)) - start;
        final top = tester.getTopLeft(_sea);
        await tester.dragFrom(start, way / way.distance * 40);
        await tester.pumpAndSettle();
        expect(_label(tester, _edge(e)), contains('bridges $count'));
        expect(tester.getTopLeft(_sea), top);
      }
    }
    semantics.dispose();
  });

  testWidgets('finished islands are dimmed only with the helper on', (
    tester,
  ) async {
    for (final dim in [true, false]) {
      final semantics = tester.ensureSemantics();
      final rules = await _pumpBoard(tester, dim: dim);
      for (var e = 0; e < _puzzle.solution.length; e++) {
        rules.apply(BridgeMove(e, _puzzle.solution[e]));
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: const BridgesView().board(rules, rules.apply, (_) => dim),
            ),
          ),
        ),
      );
      expect(
        _label(tester, _island(0)),
        dim ? contains('complete') : isNot(contains('complete')),
      );
      semantics.dispose();
    }
  });

  for (final width in [320.0, 360.0, 1024.0]) {
    for (final difficulty in Difficulty.values) {
      testWidgets('${difficulty.name} board fits at ${width.round()} dp', (
        tester,
      ) async {
        await _pumpBoard(tester, width: width, difficulty: difficulty);
        final box = tester.getRect(_sea);
        expect(box.width, closeTo(box.height, 0.5));
        expect(box.left, greaterThanOrEqualTo(0));
        expect(box.right, lessThanOrEqualTo(width));
        expect(box.width, lessThanOrEqualTo(420));
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('at 360 dp and 2x text the actions are on one line', (
    tester,
  ) async {
    await _open(tester);
    const tips = ['Hint', 'Undo', 'Restart', 'Puzzle settings'];
    final buttons = [for (final tip in tips) find.byTooltip(tip)];
    await tester.ensureVisible(buttons.last);
    await tester.pumpAndSettle();
    expect({for (final b in buttons) tester.getCenter(b).dy}, hasLength(1));
    for (final b in buttons) {
      expect(tester.getRect(b).left, greaterThanOrEqualTo(0));
      expect(tester.getRect(b).right, lessThanOrEqualTo(360.01));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('hint, then fill it in', (tester) async {
    await _open(tester);
    await tapAndSettle(tester, find.byTooltip('Hint'));
    expect(find.text('Hints 1'), findsOneWidget);
    await tapAndSettle(tester, find.text('Fill it in'));
    expect(find.text('Fill it in'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a solved puzzle is read only: board, no actions', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _open(
      tester,
      prefs: {
        'result|bridges|2026-12-12|easy':
            '{"moves":9,"elapsedMs":9000,"solvedOn":"2026-12-12",'
            '"mistakes":0,"hints":0}',
      },
    );
    expect(find.byType(ReadOnlyBoard), findsOneWidget);
    expect(find.byTooltip('Hint'), findsNothing);
    expect(find.byTooltip('Undo'), findsNothing);
    expect(
      _label(tester, _edge(_line)),
      contains('bridges ${_puzzle.solution[_line]}'),
    );
    await tester.ensureVisible(_sea);
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(_edge(_line)));
    await tester.pumpAndSettle();
    expect(
      _label(tester, _edge(_line)),
      contains('bridges ${_puzzle.solution[_line]}'),
    );
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('the rules and a picture show the first time', (tester) async {
    await _open(tester, prefs: const {});
    expect(find.text('How to play Bridges'), findsOneWidget);
    expect(find.textContaining('bridges never cross'), findsOneWidget);
    expect(find.text('The 2 has two bridges.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
