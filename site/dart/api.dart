/// What the website asks the engine, as JSON values: the app's own days and
/// hints. Pure Dart, so the VM can test it; `engine.dart` is its Web Worker.
library;

import 'package:dailygrid/core/bridges.dart';
import 'package:dailygrid/core/bridges_kind.dart';
import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/crowns.dart';
import 'package:dailygrid/core/crowns_kind.dart';
import 'package:dailygrid/core/grid_rules.dart';
import 'package:dailygrid/core/hint.dart';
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

import 'any/any.dart';

const List<PuzzleKind<Object?, Object?>> kinds = [
  lightsOutKind,
  sudokuKind,
  takuzuKind,
  crownsKind,
  bridgesKind,
  minesKind,
];

/// Answers `{id, op, kind, date, difficulty}` with `{id, ok}` or `{id, error}`.
/// For typed-in puzzles, `{id, op, kind, input}` asks to `solve` and
/// `{id, op, kind, input, board}` for the `conflicts`: see `any/any.dart`.
///
/// Only days before [today] are given out. Only Dart passes [today]; a request
/// cannot, so for the website it is the local day.
Map<String, Object?> handle(Object? request, {CalendarDate? today}) {
  final map = request is Map ? request : const {};
  try {
    final op = map['op'];
    if (op == 'solve' || op == 'conflicts') {
      final kind = map['kind'] as String;
      return {
        'id': map['id'],
        'ok': op == 'solve'
            ? solve(kind, map['input'])
            : conflicts(kind, map['input'], map['board']),
      };
    }
    if (op != 'daily' && op != 'walkthrough') {
      throw ArgumentError.value(op, 'op');
    }
    final kind = kinds.firstWhere((k) => k.id == map['kind']);
    final difficulty = Difficulty.values.byName(map['difficulty'] as String);
    final text = map['date'] as String;
    final date = CalendarDate.parse(text);
    // Only real days, written one way: the text goes into the seed.
    if (date.addDays(0) != date || '$date' != text) {
      throw ArgumentError.value(text, 'date');
    }
    if (!date.isBefore(today ?? CalendarDate.of(DateTime.now())) ||
        date.isBefore(kind.firstDate)) {
      throw ArgumentError.value(text, 'date', 'not available');
    }
    final daily = Daily(kind, date, difficulty);
    return {
      'id': map['id'],
      'ok': op == 'daily'
          ? layout(daily.puzzle)
          : walkthrough(kind, daily.puzzle),
    };
  } catch (error) {
    return {'id': map['id'], 'error': '$error'};
  }
}

/// What a solver sees of [puzzle] at the start.
Map<String, Object> layout(Object? puzzle) => switch (puzzle) {
  LightsOutPuzzle p => {
    'size': lightsOutSize,
    'board': _lights(p.board),
    'optimum': p.optimum,
  },
  SudokuPuzzle p => {'size': 9, 'givens': p.givens},
  TakuzuPuzzle p => {'size': p.size, 'givens': p.givens},
  CrownsPuzzle p => {'size': p.size, 'regions': p.regions},
  BridgesPuzzle p => {
    'size': p.size,
    'islands': p.map.cells,
    'numbers': p.map.numbers,
    'edges': [
      for (final (a, b) in p.map.edges) [a, b],
    ],
    'crossing': p.map.crossing,
  },
  MinesPuzzle p => {
    'width': p.width,
    'height': p.height,
    'mines': p.mineCount,
    'start': p.start,
    'view': p.opening(),
  },
  _ => throw ArgumentError.value(puzzle, 'puzzle'),
};

/// The board at the start and after every hint until [puzzle] is solved. Lights
/// Out has no explanations: its steps are the presses of a shortest solution.
Map<String, Object> walkthrough(
  PuzzleKind<Object?, Object?> kind,
  Object? puzzle,
) {
  final rules = kind.rules(puzzle);
  final start = _board(rules);
  final steps = <Object>[];
  void add(HintExplanation hint) => steps.add({
    'hint': {
      // No technique: nothing is claimed about why.
      'technique': puzzle is LightsOutPuzzle ? null : hint.technique,
      'cell': hint.cell,
      'value': hint.value,
      'focus': hint.focus,
      'evidence': hint.evidence,
      'eliminated': hint.eliminated,
      'args': puzzle is LightsOutPuzzle ? const <String, Object>{} : hint.args,
    },
    'board': _board(rules),
  });

  if (puzzle is LightsOutPuzzle) {
    for (final cell in kind.registry.first.engine.solve(puzzle)!) {
      rules.apply(cell);
      add(
        HintExplanation(
          technique: '',
          kind: HintKind.place,
          cell: cell as int,
          value: 1,
        ),
      );
    }
  } else {
    final explaining = rules as ExplainsHints;
    while (!rules.solved) {
      final hint = explaining.explainHint();
      if (hint == null || explaining.fillHint(hint) == MoveResult.ignored) {
        throw StateError('no hint leads on');
      }
      add(hint);
    }
  }
  return {'start': start, 'steps': steps};
}

/// A copy of the board as it is now.
Object _board(PuzzleRules<Object?> rules) => switch (rules) {
  LightsOutRules r => _lights(r.board),
  GridRules r => List.of(r.cells),
  BridgesRules r => List.of(r.bridges),
  MinesRules r => {
    'view': List.of(r.view),
    'flags': [
      for (var cell = 0; cell < r.view.length; cell++)
        if (r.isFlagged(cell)) cell,
    ],
  },
  _ => throw ArgumentError.value(rules, 'rules'),
};

List<int> _lights(int board) => [
  for (var cell = 0; cell < lightsOutCells; cell++) board >> cell & 1,
];
