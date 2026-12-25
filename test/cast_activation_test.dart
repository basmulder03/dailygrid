/// The cast from its first day (issue #45), with the date the app ships.
library;

import 'dart:math';

import 'package:dailygrid/core/bridges.dart';
import 'package:dailygrid/core/bridges_kind.dart';
import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/cast.dart';
import 'package:dailygrid/core/crowns.dart';
import 'package:dailygrid/core/crowns_kind.dart';
import 'package:dailygrid/core/lights_out.dart';
import 'package:dailygrid/core/lights_out_kind.dart';
import 'package:dailygrid/core/mines.dart';
import 'package:dailygrid/core/mines_kind.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/core/sudoku.dart';
import 'package:dailygrid/core/sudoku_kind.dart';
import 'package:dailygrid/core/takuzu.dart';
import 'package:dailygrid/core/takuzu_kind.dart';
import 'package:dailygrid/data/app_model.dart';
import 'package:dailygrid/data/cast_names.dart';
import 'package:dailygrid/data/progress_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const List<(PuzzleKind<Object?, Object?>, PuzzleEngine<Object?, Object?>)>
frozen = [
  (lightsOutKind, LightsOutV1()),
  (sudokuKind, SudokuV1()),
  (takuzuKind, TakuzuV1()),
  (crownsKind, CrownsV1()),
  (bridgesKind, BridgesV1()),
  (minesKind, MinesV1()),
];

/// The app on a new device, which draws its names with [seed].
Future<AppModel> _device(int seed) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return AppModel(
    ProgressStore(prefs),
    castNames: await loadCastNames(prefs, Random(seed)),
  );
}

List<(String, int, int, int, int)> _rows(List<RivalResult> results) => [
  for (final r in results) (r.name, r.moves, r.timeMs, r.mistakes, r.hints),
];

void main() {
  const first = CalendarDate(2027, 2, 1);
  final before = first.addDays(-1);

  test('the cast starts on 1 February 2027', () {
    expect(castFrom, first);
  });

  test('the day before has the engines\' own rivals', () async {
    final model = await _device(1);
    expect(model.castOn(before), isNull);
    for (final (kind, _) in frozen) {
      final daily = Daily(kind, before, Difficulty.easy);
      expect(
        _rows(model.rivalsFor(daily, model.castOn(before))),
        _rows(daily.rivals()),
        reason: kind.id,
      );
    }
  });

  test('from the first day 12 rivals, named per device', () async {
    final one = await _device(1);
    final other = await _device(2);
    expect(one.castNames, isNot(other.castNames));
    for (final date in [first, first.addDays(1)]) {
      expect(one.castOn(date), 1);
      for (final (kind, _) in frozen) {
        final daily = Daily(kind, date, Difficulty.easy);
        final a = one.rivalsFor(daily, one.castOn(date));
        final b = other.rivalsFor(daily, other.castOn(date));
        expect(a, hasLength(12), reason: kind.id);
        expect([for (final r in a) r.name], one.castNames);
        expect([for (final r in b) r.name], other.castNames);
        expect(
          [for (final r in a) (r.moves, r.timeMs, r.mistakes, r.hints)],
          [for (final r in b) (r.moves, r.timeMs, r.mistakes, r.hints)],
          reason: kind.id,
        );
      }
    }
  });

  test('boards are those of the frozen engines on both sides', () {
    for (final date in [before, first]) {
      for (final (kind, engine) in frozen) {
        for (final difficulty in Difficulty.values) {
          final seed = 'dg1|${kind.id}|v1|$date|${difficulty.name}';
          expect(
            kind.encodePuzzle(Daily(kind, date, difficulty).puzzle),
            kind.encodePuzzle(engine.generate(seed, difficulty)),
            reason: seed,
          );
        }
      }
    }
  });
}
