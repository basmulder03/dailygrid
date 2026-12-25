/// Writes the screenshots in docs/screenshots/. Run by hand, see README.md;
/// `flutter test` does not pick it up.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/crowns_kind.dart';
import 'package:dailygrid/core/grid.dart';
import 'package:dailygrid/core/grid_rules.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/sudoku_kind.dart';
import 'package:dailygrid/data/progress_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/pump.dart';

/// A phone of about 360x740 dp.
const _size = Size(360, 740);
const _scale = 2.0;
const _today = CalendarDate(2026, 12, 8);
const _difficulty = Difficulty.medium;

/// A streak of five days up to today, a few puzzles solved today and the how-to
/// of the boards already seen.
Map<String, Object> _progress() {
  String result(String date) =>
      '{"moves":24,"elapsedMs":184000,"solvedOn":"$date",'
      '"mistakes":0,"hints":0}';
  return {
    for (var day = 0; day < 5; day++)
      'result|lightsout|${_today.addDays(-day)}|easy': result(
        '${_today.addDays(-day)}',
      ),
    for (final key in [
      'lightsout|$_today|medium',
      'lightsout|$_today|hard',
      'sudoku|$_today|easy',
      'crowns|$_today|easy',
      'takuzu|$_today|easy',
    ])
      'result|$key': result('$_today'),
    'seen|howto|sudoku': true,
    'seen|howto|crowns': true,
  };
}

/// Every n-th cell of [cells], for entries that look spread over the board.
List<int> _spread(List<int> cells, int count) => [
  for (var i = 0; i < count; i++) cells[i * cells.length ~/ count],
];

void _playSudoku(GridRules rules) {
  final empty = [
    for (var c = 0; c < rules.givens.length; c++)
      if (!rules.isGiven(c)) c,
  ];
  final filled = _spread(empty, 9);
  for (final c in filled) {
    rules.apply(GridMove.enter(c, rules.solution[c]));
  }
  final noted = empty.where((c) => !filled.contains(c)).toList();
  for (final c in _spread(noted, 3)) {
    rules.apply(GridMove.note(c, rules.solution[c]));
    rules.apply(GridMove.note(c, rules.solution[c] % 9 + 1));
  }
}

void _playCrowns(GridRules rules) {
  final crowns = [
    for (var c = 0; c < rules.solution.length; c++)
      if (rules.solution[c] == 1) c,
  ];
  for (final c in [crowns[0], crowns[3]]) {
    rules.apply(GridMove.enter(c, 1));
  }
  // A few crosses of the player's own, low on the board.
  final open = [
    for (var c = rules.solution.length ~/ 2; c < rules.solution.length; c++)
      if (rules.solution[c] == 0) c,
  ];
  for (final c in _spread(open, 5)) {
    rules.apply(GridMove.cross(c, 1));
  }
}

Future<void> _loadFonts() async {
  for (final (family, asset) in [
    ('Nunito', 'assets/fonts/Nunito-Variable.ttf'),
    ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
  ]) {
    await (FontLoader(family)..addFont(rootBundle.load(asset))).load();
  }
}

Future<void> _capture(WidgetTester tester, String name) async {
  expect(tester.takeException(), isNull);
  // The root layer already holds the device pixel ratio.
  final layer = tester.binding.renderViews.single.debugLayer! as OffsetLayer;
  await tester.runAsync(() async {
    final image = await layer.toImage(Offset.zero & _size * _scale);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('docs/screenshots/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
    image.dispose();
  });
}

/// The app with [_progress] on the phone of the screenshots.
Future<void> _shoot(
  WidgetTester tester,
  Brightness brightness,
  String name, {
  PuzzleKind<Object?, GridMove>? board,
  bool noting = false,
}) async {
  // Tests draw shadows as solid outlines and would show the debug banner.
  debugDisableShadows = false;
  WidgetsApp.debugAllowBannerOverride = false;
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  await tester.runAsync(_loadFonts);
  final model = await pumpPhone(tester, prefs: _progress());
  tester.view.physicalSize = _size * _scale;
  tester.view.devicePixelRatio = _scale;

  // A started game, so that home shows it and the board opens with it.
  final games = <(PuzzleKind<Object?, GridMove>, void Function(GridRules))>[
    (sudokuKind, _playSudoku),
    (crownsKind, _playCrowns),
  ];
  for (final (kind, moves) in games) {
    final daily = (await tester.runAsync(
      () => model.dailies.load(kind, _today, _difficulty),
    ))!;
    final rules = kind.rules(daily.puzzle) as GridRules;
    moves(rules);
    final saved = rules.encode();
    await model.store.saveGame(
      _today,
      _difficulty,
      SavedGame(
        board: saved.board,
        moves: 14,
        elapsedMs: 137000,
        history: saved.history,
        mistakes: 0,
        hints: 0,
      ),
      kind: kind,
    );
  }
  model.progressChanged();
  await tester.pumpAndSettle();
  expect(model.streak, 5);

  if (board != null) {
    await openDifficulty(tester, board.id);
    await tapAndSettle(
      tester,
      find.byKey(ValueKey('difficulty-${_difficulty.name}')),
    );
  }
  if (noting) {
    await tapAndSettle(tester, find.byTooltip('Notes'));
  }
  await _capture(tester, '$name-${brightness.name}');
  // Leave the game screen, so that its timers stop.
  await tester.pumpWidget(const SizedBox());
  debugDisableShadows = true;
  WidgetsApp.debugAllowBannerOverride = true;
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('home, ${brightness.name}', (tester) async {
      await _shoot(tester, brightness, 'home');
    });
    testWidgets('sudoku, ${brightness.name}', (tester) async {
      await _shoot(tester, brightness, 'sudoku', board: sudokuKind);
    });
    testWidgets('sudoku with Notes on, ${brightness.name}', (tester) async {
      await _shoot(
        tester,
        brightness,
        'sudoku-notes',
        board: sudokuKind,
        noting: true,
      );
    });
    testWidgets('crowns, ${brightness.name}', (tester) async {
      await _shoot(tester, brightness, 'crowns', board: crownsKind);
    });
  }
}
