/// Every screen in the pseudo-locale en_XA on a 360 dp phone: any English left
/// in it is hardcoded, and longer text must not overflow.
library;

import 'dart:async';
import 'dart:io';

import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/lights_out.dart';
import 'package:dailygrid/core/mines.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/data/app_model.dart';
import 'package:dailygrid/data/daily_loader.dart';
import 'package:dailygrid/l10n/gen/app_localizations.dart';
import 'package:dailygrid/ui/puzzle_view.dart';
import 'package:dailygrid/ui/puzzles.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import '../tool/pseudo_arb.dart';
import 'fake_puzzle.dart';
import 'pump.dart';

const _locale = Locale('en', 'XA');
const _day = CalendarDate(2026, 12, 20);
final _l10n = lookupAppLocalizations(_locale);

/// Text that may stay plain: rival names (frozen) and region letters.
final _names = <String>{};

/// Weekdays and months, which `intl` writes into marked messages.
final _dates = <String>{};

/// Flutter's own words, which are not the app's to translate.
const _flutter = DefaultMaterialLocalizations();
final _framework = {
  _flutter.backButtonTooltip,
  _flutter.modalBarrierDismissLabel,
  _flutter.bottomSheetLabel,
  _flutter.scrimLabel,
  _flutter.scrimOnTapHint(_flutter.bottomSheetLabel),
  _flutter.dialogLabel,
  _flutter.alertDialogLabel,
};

/// The plain English in [text], or null if there is none.
String? _hardcoded(String text) {
  if (_framework.contains(text)) return null;
  var outside = text;
  final inside = StringBuffer();
  final marked = RegExp('⟦([^⟦⟧]*)⟧');
  while (marked.hasMatch(outside)) {
    outside = outside.replaceAllMapped(marked, (m) {
      inside.write('${m[1]} ');
      return ' ';
    });
  }
  Iterable<String> words(String s, Set<String> allowed) =>
      RegExp('[A-Za-z]+').allMatches(s).map((m) => m[0]!).where((word) {
        return !allowed.contains(word) && !RegExp(r'^[A-J]$').hasMatch(word);
      });
  final left = [
    ...words(outside, _names),
    ...words(inside.toString(), {..._names, ..._dates}),
  ];
  return left.isEmpty ? null : '"$text" has $left';
}

/// Checks all visible and spoken text of the screen, and that nothing
/// overflowed.
void _check(WidgetTester tester, String screen) {
  expect(tester.takeException(), isNull, reason: screen);
  final texts = <String>{
    for (final element in find.byType(RichText).evaluate())
      (element.widget as RichText).text.toPlainText(
        includeSemanticsLabels: false,
      ),
  };
  void visit(SemanticsNode node) {
    final data = node.getSemanticsData();
    texts.addAll([data.label, data.value, data.hint, data.tooltip]);
    for (final id in data.customSemanticsActionIds ?? const <int>[]) {
      final action = CustomSemanticsAction.getAction(id)!;
      texts.addAll([action.label ?? '', action.hint ?? '']);
    }
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  visit(
    tester.binding.renderViews.single.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  expect(texts.join(), contains('⟦'), reason: screen);
  expect(texts.map(_hardcoded).nonNulls.toList(), isEmpty, reason: screen);
}

Future<AppModel> _pump(
  WidgetTester tester, {
  Map<String, Object> prefs = const {},
  CalendarDate today = _day,
  List<PuzzleView<Object?, Object?>> puzzles = puzzleViews,
  Generate? generate,
}) => pumpPhone(
  tester,
  locale: _locale,
  prefs: prefs,
  clock: () => DateTime(today.year, today.month, today.day, 12),
  puzzles: puzzles,
  generate: generate,
);

Future<void> _tap(WidgetTester tester, Finder finder) =>
    tapAndSettle(tester, finder);

Future<void> _back(WidgetTester tester) async {
  tester.state<NavigatorState>(find.byType(Navigator)).pop();
  await tester.pumpAndSettle();
}

/// Opens the easy puzzle of [kind] from home, waiting until it is made.
Future<void> _open(
  WidgetTester tester,
  AppModel model,
  PuzzleKind<Object?, Object?> kind,
) async {
  await openDifficulty(tester, kind.id);
  _check(tester, '${kind.id} difficulty sheet');
  final easy = find.byKey(const ValueKey('difficulty-easy'));
  await tester.ensureVisible(easy);
  await tester.pumpAndSettle();
  await tester.tap(easy);
  await tester.pump();
  for (var i = 0; i < 2000; i++) {
    if (model.dailies.ready(kind, model.selected, Difficulty.easy) != null) {
      break;
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

/// Solves the open Lights Out or Mines puzzle by tapping.
Future<void> _solve(WidgetTester tester, Object? puzzle) async {
  final cells = puzzle is MinesPuzzle
      ? [
          for (final (cell, mine) in puzzle.mines.indexed)
            if (mine == 0) cell,
        ]
      : const LightsOutV1().solve(puzzle as LightsOutPuzzle)!;
  for (final cell in cells) {
    if (find.text(_l10n.solved).evaluate().isNotEmpty) break;
    await _tap(tester, find.byKey(ValueKey('cell-$cell')));
  }
}

void main() {
  setUpAll(() async {
    // The real font, so that widths are those of a phone.
    final font = rootBundle.load('assets/fonts/Nunito-Variable.ttf');
    await (FontLoader('Nunito')..addFont(font)).load();
    await initializeDateFormatting('en');
    for (var i = 0; i < 366; i++) {
      final date = DateTime.utc(2026, 1, 1 + i);
      for (final pattern in ['EEEE', 'EEE', 'MMMM', 'MMM']) {
        _dates.add(DateFormat(pattern, 'en').format(date));
      }
    }
  });

  test('app_en_XA.arb is in sync with app_en.arb', () {
    expect(
      File('lib/l10n/app_en_XA.arb').readAsStringSync(),
      pseudoArb(File('lib/l10n/app_en.arb').readAsStringSync()),
      reason: 'run: dart run tool/pseudo_arb.dart',
    );
  });

  test('plain English is told from the pseudo-locale', () {
    expect(_hardcoded(_l10n.settings), isNull);
    expect(_hardcoded('${_l10n.settings}: 3'), isNull);
    expect(_hardcoded('Settings'), isNotNull);
    expect(_hardcoded('${_l10n.settings} now'), isNotNull);
    expect(_hardcoded(_l10n.puzzleTitle('Sudoku', '1')), isNotNull);
  });

  testWidgets('the app does not ship the pseudo-locale', (tester) async {
    tester.platformDispatcher.localesTestValue = const [_locale];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await pumpPhone(tester);
    expect(find.byTooltip('Settings'), findsOneWidget);
  });

  testWidgets('home and settings', (tester) async {
    final semantics = tester.ensureSemantics();
    const later = FakeLaterView();
    // A fake has no localised name, so its id is shown.
    _names.add(later.kind.id);
    final model = await _pump(
      tester,
      // First, so that it is on screen: what is far off has no semantics.
      puzzles: [later, ...puzzleViews],
      prefs: {
        'game|sudoku|$_day|easy':
            '{"board":[],"moves":1,"elapsedMs":1,"history":[]}',
        for (final d in Difficulty.values)
          'result|lightsout|$_day|${d.name}':
              '{"moves":1,"elapsedMs":1,"solvedOn":"$_day"}',
      },
    );
    _check(tester, 'home');
    model.select(launchDate);
    await tester.pumpAndSettle();
    expect(
      find.byKey(ValueKey('tile-reason-${later.kind.id}')),
      findsOneWidget,
    );
    _check(tester, 'home with unreleased puzzles');
    await _tap(tester, find.byTooltip(_l10n.settings));
    _check(tester, 'settings');
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    _check(tester, 'settings, scrolled');
    semantics.dispose();
  });

  testWidgets('home before the first puzzle', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, today: launchDate.addDays(-1));
    _check(tester, 'home before launch');
    semantics.dispose();
  });

  testWidgets('a puzzle being made, and failing', (tester) async {
    final semantics = tester.ensureSemantics();
    final made = Completer<Object?>();
    await _pump(tester, generate: (_, _, _) => made.future);
    await openDifficulty(tester, 'sudoku');
    await tester.tap(find.byKey(const ValueKey('difficulty-easy')));
    // The spinner never settles.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    _check(tester, 'making');
    made.completeError(StateError('no puzzle'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isStateError);
    _check(tester, 'failed');
    semantics.dispose();
  });

  for (final view in puzzleViews) {
    final kind = view.kind;
    testWidgets('${kind.id}: how-to, game, settings, hint and result', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final model = await _pump(tester, puzzles: [view]);
      await _open(tester, model, kind);
      _check(tester, 'how-to');
      await _tap(tester, find.text(_l10n.gotIt));
      _check(tester, 'game');
      if (view.helpers.isNotEmpty) {
        await _tap(tester, find.byTooltip(_l10n.puzzleSettings));
        _check(tester, 'puzzle settings');
        await _back(tester);
      }
      await _tap(tester, find.byTooltip(_l10n.hintTooltip));
      expect(find.text(_l10n.hintClose), findsOneWidget);
      _check(tester, 'hint');
      semantics.dispose();
    });

    testWidgets('${kind.id}: solved, scoreboard and share', (tester) async {
      final semantics = tester.ensureSemantics();
      final shared = <String>[];
      const channel = MethodChannel('io.github.basmulder03.dailygrid/share');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        shared.add(call.arguments as String);
        // So that it is copied instead, with a message saying so.
        throw PlatformException(code: 'none');
      });
      final model = await _pump(
        tester,
        puzzles: [view],
        prefs: {
          'result|${kind.id}|$_day|easy':
              '{"moves":9,"elapsedMs":3723000,"solvedOn":"$_day",'
              '"mistakes":2,"hints":1,"rivalsBeaten":1,"rivalCount":5}',
        },
      );
      final daily = Daily(kind, _day, Difficulty.easy);
      _names.addAll(daily.rivals().map((rival) => rival.name));
      await _open(tester, model, kind);
      _check(tester, 'solved');
      final share = find.text(_l10n.share);
      await _tap(tester, share);
      expect(_hardcoded(shared.single), isNull);
      _check(tester, 'copied message');
      semantics.dispose();
    });
  }

  for (final view in puzzleViews) {
    final kind = view.kind;
    if (kind.id != 'lightsout' && kind.id != 'mines') continue;
    testWidgets('${kind.id}: just solved, then replayed', (tester) async {
      final semantics = tester.ensureSemantics();
      final model = await _pump(
        tester,
        puzzles: [view],
        prefs: {'seen|howto|${kind.id}': true},
      );
      final daily = Daily(kind, _day, Difficulty.easy);
      _names.addAll(daily.rivals().map((rival) => rival.name));
      await _open(tester, model, kind);
      await _solve(tester, daily.puzzle);
      _check(tester, 'just solved');
      await _tap(tester, find.text(_l10n.playAgain));
      // A wasted tap or two, so that the replay differs from the first solve.
      if (daily.puzzle case final MinesPuzzle mines) {
        final mine = mines.mines.indexOf(1);
        await _tap(tester, find.byKey(ValueKey('cell-$mine')));
      } else {
        await _tap(tester, find.byKey(const ValueKey('cell-0')));
        await _tap(tester, find.byKey(const ValueKey('cell-0')));
      }
      await _solve(tester, daily.puzzle);
      _check(tester, 'replayed');
      semantics.dispose();
    });
  }
}
