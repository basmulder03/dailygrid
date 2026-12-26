import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/cast.dart' as cast;
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/data/app_model.dart';
import 'package:dailygrid/data/daily_loader.dart';
import 'package:dailygrid/data/infinite_loader.dart';
import 'package:dailygrid/data/progress_store.dart';
import 'package:dailygrid/ui/app.dart';
import 'package:dailygrid/ui/puzzle_view.dart';
import 'package:dailygrid/ui/puzzles.dart';
import 'package:dailygrid/ui/svg_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The app on a phone [width] logical pixels wide, with [prefs] stored.
Future<AppModel> pumpPhone(
  WidgetTester tester, {
  Map<String, Object> prefs = const {},
  Clock? clock,
  Stopwatch Function() stopwatch = Stopwatch.new,
  double width = 360,
  double height = 640,
  double textScale = 1,
  List<PuzzleView<Object?, Object?>> puzzles = puzzleViews,
  Generate? generate,
  bool pregenerate = false,
  Locale? locale,
  CalendarDate castFrom = cast.castFrom,
  InfiniteGenerate? infiniteGenerate,
}) async {
  await tester.runAsync(() => SvgIcons.load(rootBundle));
  tester.view.physicalSize = Size(width * 3, height * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  if (textScale != 1) {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }
  SharedPreferences.setMockInitialValues(Map.of(prefs));
  final store = ProgressStore(await SharedPreferences.getInstance());
  final model = AppModel(
    store,
    clock: clock ?? () => DateTime(2026, 12, 8, 12),
    stopwatch: stopwatch,
    generate: generate,
    castFrom: castFrom,
  );
  await tester.pumpWidget(
    DailygridApp(
      model: model,
      puzzles: puzzles,
      pregenerate: pregenerate,
      locale: locale,
      infiniteGenerate: infiniteGenerate,
    ),
  );
  return model;
}

Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Stored results that unlock [upTo] and the levels below it on [date].
Map<String, Object> unlockedTo(
  PuzzleKind<Object?, Object?> kind,
  Difficulty upTo,
  String date,
) => {
  for (final d in Difficulty.values.where((d) => d.index < upTo.index))
    'result|${kind.id}|$date|${d.name}':
        '{"moves":1,"elapsedMs":1,"solvedOn":"$date"}',
};

/// Opens the difficulty sheet of the puzzle [kindId] from the home screen.
Future<void> openDifficulty(WidgetTester tester, String kindId) =>
    tapAndSettle(tester, find.byKey(ValueKey('tile-$kindId')));

/// Taps [cell] of a tap-only grid until its spoken label says [state], or the
/// puzzle is solved.
Future<void> tapTo(WidgetTester tester, int cell, String state) async {
  final finder = find.byKey(ValueKey('cell-$cell'));
  for (var taps = 0; taps < 3; taps++) {
    if (find.text('Solved!').evaluate().isNotEmpty) return;
    if (tester.getSemantics(finder).label.split(', ').contains(state)) return;
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await tester.pump();
  }
  expect(tester.getSemantics(finder).label.split(', '), contains(state));
}
