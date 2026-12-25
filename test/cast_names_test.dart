import 'dart:convert';
import 'dart:math';

import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/core/sudoku_kind.dart';
import 'package:dailygrid/data/app_model.dart';
import 'package:dailygrid/data/cast_names.dart';
import 'package:dailygrid/data/game_session.dart';
import 'package:dailygrid/data/progress_store.dart';
import 'package:dailygrid/l10n/gen/app_localizations.dart';
import 'package:dailygrid/ui/accents.dart';
import 'package:dailygrid/ui/cast_avatar.dart';
import 'package:dailygrid/ui/scoreboard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'contrast_test.dart' show contrast;

const _key = 'rivals|names|v1';
const _cutoff = CalendarDate(2026, 12, 1);
const _date = CalendarDate(2026, 12, 8);
const _v1 = ['Ada', 'Bo', 'Cleo', 'Dex', 'Echo'];

Future<SharedPreferences> _prefs([Map<String, Object> values = const {}]) {
  SharedPreferences.setMockInitialValues(Map.of(values));
  return SharedPreferences.getInstance();
}

Future<AppModel> _model({CalendarDate from = _cutoff}) async => AppModel(
  ProgressStore(await _prefs()),
  clock: () => DateTime(2026, 12, 8, 12),
  castFrom: from,
);

Future<void> _showScoreboard(WidgetTester tester, int? cast) async {
  final model = await _model();
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SingleChildScrollView(
          child: Scoreboard(
            model: model,
            daily: Daily(sudokuKind, _date, Difficulty.hard),
            result: SolveResult(
              moves: 50,
              elapsedMs: 300000,
              solvedOn: _date,
              cast: cast,
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  test('the pool has distinct names, none of them a V1 rival', () {
    expect(castNamePool.toSet(), hasLength(castNamePool.length));
    expect(castNamePool.length, greaterThanOrEqualTo(55));
    expect(castNamePool.toSet().intersection(_v1.toSet()), isEmpty);
  });

  test('names are drawn once, stay, and differ by seed', () async {
    final prefs = await _prefs();
    final names = await loadCastNames(prefs, Random(1));
    expect(names.toSet(), hasLength(12));
    expect(jsonDecode(prefs.getString(_key)!), names);
    expect(await loadCastNames(prefs, Random(2)), names);
    expect(await loadCastNames(await _prefs(), Random(2)), isNot(names));
  });

  test('stored names need not be in the pool', () async {
    final names = [for (var i = 0; i < 12; i++) 'Old $i'];
    final prefs = await _prefs({_key: jsonEncode(names)});
    expect(await loadCastNames(prefs, Random(1)), names);
  });

  test('a corrupt or wrong value is redrawn', () async {
    for (final bad in <Object>[
      7,
      'not json',
      '{}',
      '["Kai"]',
      jsonEncode(List.filled(12, 'Kai')),
      jsonEncode(List.generate(12, (i) => i)),
    ]) {
      final prefs = await _prefs({_key: bad});
      final names = await loadCastNames(prefs, Random(1));
      expect(names.toSet(), hasLength(12), reason: '$bad');
      expect(jsonDecode(prefs.getString(_key)!), names, reason: '$bad');
    }
  });

  test('a finished game stores the cast of its date', () async {
    for (final (from, cast, count) in [
      (_cutoff, 1, 12),
      (_date.addDays(1), null, 5),
    ]) {
      final model = await _model(from: from);
      final daily = Daily(sudokuKind, _date, Difficulty.hard);
      final session = GameSession<Object?, Object?>(model, daily)..resume();
      for (final move in entryFor(
        _date,
        sudokuKind.registry,
      ).engine.solve(daily.puzzle)!) {
        session.press(move);
      }
      final stored = model.result(_date, Difficulty.hard, kind: sudokuKind)!;
      expect(stored.cast, cast);
      expect(stored.rivalCount, count);
      session.dispose();
    }
  });

  testWidgets('a result without a cast keeps V1 after the cutoff', (
    tester,
  ) async {
    await _showScoreboard(tester, null);
    for (final name in _v1) {
      expect(find.text(name), findsOneWidget);
    }
    expect(find.text('Simulated rival'), findsNWidgets(5));
    expect(find.byType(CastAvatar), findsNothing);
  });

  testWidgets('a result with a cast shows its 12 rivals', (tester) async {
    await _showScoreboard(tester, 1);
    for (final name in defaultCastNames) {
      expect(find.text(name), findsOneWidget);
    }
    expect(find.text('Simulated rival'), findsNWidgets(12));
    expect(find.byType(CastAvatar), findsNWidgets(12));
    expect(find.text('Ada'), findsNothing);
  });

  test('every avatar has its own colour, legible in both themes', () {
    expect(castColors.toSet(), hasLength(12));
    for (final brightness in Brightness.values) {
      for (final fill in castColors) {
        expect(
          contrast(accentInk(brightness), fill),
          greaterThanOrEqualTo(4.5),
        );
      }
    }
  });
}
