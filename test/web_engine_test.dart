import 'dart:convert';

import 'package:dailygrid/core/bridges.dart';
import 'package:dailygrid/core/bridges_kind.dart';
import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/crowns.dart';
import 'package:dailygrid/core/lights_out.dart';
import 'package:dailygrid/core/mines.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/core/sudoku.dart';
import 'package:dailygrid/core/takuzu.dart';
import 'package:flutter_test/flutter_test.dart';

import '../site/dart/api.dart';

const _today = CalendarDate(2027, 1, 10);

Map<String, Object?> _ask(
  String op,
  String kind,
  String date, {
  String difficulty = 'easy',
  CalendarDate? today = _today,
}) => handle({
  'id': 7,
  'op': op,
  'kind': kind,
  'date': date,
  'difficulty': difficulty,
}, today: today);

void main() {
  test('only real days from the first one up to yesterday are given', () {
    for (final kind in kinds) {
      for (final date in ['2026-12-01', '2027-01-09']) {
        expect(_ask('daily', kind.id, date)['ok'], isNotNull, reason: date);
      }
      for (final op in ['daily', 'walkthrough']) {
        for (final date in [
          '2026-11-30',
          '2027-01-10',
          '2027-01-11',
          '2026-12-32',
          '2026-12-1',
        ]) {
          expect(_ask(op, kind.id, date)['error'], isNotNull, reason: date);
        }
      }
    }
  });

  test('without an injected clock, today is the local day', () {
    final today = CalendarDate.of(DateTime.now());
    for (final date in [today, today.addDays(1)]) {
      final answer = _ask('daily', 'lightsout', '$date', today: null);
      expect(answer['error'], contains('not available'));
    }
  });

  test('a past day is the board the app makes, for every difficulty', () {
    const date = CalendarDate(2026, 12, 24);
    for (final kind in kinds) {
      for (final difficulty in Difficulty.values) {
        final puzzle = Daily(kind, date, difficulty).puzzle;
        final Object expected = switch (puzzle) {
          LightsOutPuzzle p => [
            for (var i = 0; i < lightsOutCells; i++) p.board >> i & 1,
          ],
          SudokuPuzzle p => p.givens,
          TakuzuPuzzle p => p.givens,
          CrownsPuzzle p => p.regions,
          BridgesPuzzle p => p.picture,
          MinesPuzzle p => p.opening(),
          _ => fail('unknown puzzle'),
        };
        final ok =
            _ask('daily', kind.id, '$date', difficulty: difficulty.name)['ok']!
                as Map<String, Object>;
        final Object? board = switch (puzzle) {
          LightsOutPuzzle() => ok['board'],
          CrownsPuzzle() => ok['regions'],
          MinesPuzzle() => ok['view'],
          BridgesPuzzle p => [
            for (var cell = 0; cell < p.size * p.size; cell++)
              switch ((ok['islands']! as List).indexOf(cell)) {
                -1 => '.',
                final i => '${(ok['numbers']! as List)[i]}',
              },
          ].join(),
          _ => ok['givens'],
        };
        expect(board, expected, reason: '${kind.id} ${difficulty.name}');
      }
    }
  });

  test('a Bridges layout says which lines cross each line', () {
    const date = CalendarDate(2026, 12, 24);
    final puzzle = Daily(bridgesKind, date, Difficulty.hard).puzzle;
    final ok =
        _ask('daily', 'bridges', '$date', difficulty: 'hard')['ok']!
            as Map<String, Object>;
    expect(ok['crossing'], puzzle.map.crossing);
    expect(puzzle.map.crossing.expand((edges) => edges), isNotEmpty);
  });

  test('a walkthrough is JSON and ends on the solution', () {
    const date = CalendarDate(2026, 12, 24);
    for (final kind in kinds) {
      final puzzle = Daily(kind, date, Difficulty.easy).puzzle;
      final answer = _ask('walkthrough', kind.id, '$date');
      final ok = (jsonDecode(jsonEncode(answer)) as Map)['ok'] as Map;
      final end = ((ok['steps'] as List).last as Map)['board'];
      switch (puzzle) {
        case LightsOutPuzzle():
          expect(end, List.filled(lightsOutCells, 0));
        case SudokuPuzzle p:
          expect(end, p.solution);
        case TakuzuPuzzle p:
          expect(end, p.solution);
        case CrownsPuzzle p:
          expect(end, p.solution);
        case BridgesPuzzle p:
          expect(end, p.solution);
        case MinesPuzzle p:
          final view = (end as Map)['view'] as List;
          for (var i = 0; i < p.mines.length; i++) {
            if (p.mines[i] == 0) expect(view[i], greaterThanOrEqualTo(0));
          }
      }
    }
  });
}
