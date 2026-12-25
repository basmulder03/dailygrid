/// One line of digests per puzzle. `tool/site.sh parity` runs this on the Dart
/// VM and as JavaScript in node: the lines must be the same.
// Printing is how it reports.
// ignore_for_file: avoid_print
library;

import 'dart:convert';

import 'package:dailygrid/core/bridges.dart';
import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/crowns.dart';
import 'package:dailygrid/core/lights_out.dart';
import 'package:dailygrid/core/mines.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/core/sudoku.dart';
import 'package:dailygrid/core/takuzu.dart';

import 'api.dart';

/// The generators that only ever use their fallback.
const _bank = <String, PuzzleEngine<Object?, Object?>>{
  'lightsout': LightsOutV1(maxAttempts: 0),
  'sudoku': SudokuV1(maxAttempts: 0),
  'takuzu': TakuzuV1(maxAttempts: 0),
  'crowns': CrownsV1(maxAttempts: 0),
  'bridges': BridgesV1(maxAttempts: 0),
  'mines': MinesV1(maxAttempts: 0),
};

/// Small enough that JavaScript numbers stay exact.
String _digest(Object? value) {
  final text = jsonEncode(value);
  var hash = 0;
  for (final unit in text.codeUnits) {
    hash = (hash * 131 + unit) % 2147483647;
  }
  return '${text.length}:$hash';
}

Object? _solution(Object? puzzle) => switch (puzzle) {
  LightsOutPuzzle p => const LightsOutV1().solve(p),
  SudokuPuzzle p => p.solution,
  TakuzuPuzzle p => p.solution,
  CrownsPuzzle p => p.solution,
  BridgesPuzzle p => p.solution,
  MinesPuzzle p => p.mines,
  _ => throw ArgumentError.value(puzzle, 'puzzle'),
};

void main() {
  const last = CalendarDate(2027, 2, 1);
  for (var date = launchDate; !date.isAfter(last); date = date.addDays(1)) {
    for (final kind in kinds) {
      for (final difficulty in Difficulty.values) {
        final request = {
          'kind': kind.id,
          'date': '$date',
          'difficulty': difficulty.name,
        };
        final answers = [
          for (final op in ['daily', 'walkthrough'])
            handle({...request, 'op': op}, today: last.addDays(1)),
        ];
        if (answers.any((a) => a.containsKey('error'))) {
          throw StateError('$request: $answers');
        }
        final daily = Daily(kind, date, difficulty);
        final bank = _bank[kind.id]!.generate(daily.seed, difficulty);
        print(
          [
            kind.id,
            date,
            difficulty.name,
            for (final answer in answers) _digest(answer['ok']),
            _digest(_solution(daily.puzzle)),
            'bank',
            _digest(layout(bank)),
            _digest(_solution(bank)),
            _digest(walkthrough(kind, bank)),
          ].join(' '),
        );
      }
    }
  }
}
