import 'dart:convert';

import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/crowns.dart';
import 'package:dailygrid/core/crowns_kind.dart';
import 'package:dailygrid/core/lights_out_kind.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/core/sudoku.dart';
import 'package:dailygrid/core/sudoku_kind.dart';
import 'package:dailygrid/core/takuzu.dart';
import 'package:dailygrid/core/takuzu_kind.dart';
import 'package:dailygrid/data/puzzle_cache.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const kinds = <PuzzleKind<Object?, Object?>>[
  lightsOutKind,
  sudokuKind,
  takuzuKind,
  crownsKind,
];

Future<SharedPreferences> prefsWith(Map<String, Object> values) {
  SharedPreferences.setMockInitialValues(values);
  return SharedPreferences.getInstance();
}

/// Everything about [a] and [b] that a player or a scoreboard can see.
void expectSame(Daily<Object?, Object?> a, Daily<Object?, Object?> b) {
  expect(a.seed, b.seed);
  final (p, q) = (a.puzzle, b.puzzle);
  switch ((p, q)) {
    case (final SudokuPuzzle p, final SudokuPuzzle q):
      expect(q.givens, p.givens);
      expect(q.solution, p.solution);
      expect(q.fromBank, p.fromBank);
      expect(q.difficulty, p.difficulty);
      expect(q.steps.length, p.steps.length);
      for (var i = 0; i < p.steps.length; i++) {
        expect(q.steps[i].technique, p.steps[i].technique);
        expect(q.steps[i].cell, p.steps[i].cell);
        expect(q.steps[i].value, p.steps[i].value);
      }
    case (final TakuzuPuzzle p, final TakuzuPuzzle q):
      expect(q.givens, p.givens);
      expect(q.solution, p.solution);
      expect(q.fromBank, p.fromBank);
      expect(q.difficulty, p.difficulty);
      expect(q.steps.length, p.steps.length);
      for (var i = 0; i < p.steps.length; i++) {
        expect(q.steps[i].technique, p.steps[i].technique);
        expect(q.steps[i].cell, p.steps[i].cell);
        expect(q.steps[i].value, p.steps[i].value);
      }
    case (final CrownsPuzzle p, final CrownsPuzzle q):
      expect(q.regions, p.regions);
      expect(q.solution, p.solution);
      expect(q.fromBank, p.fromBank);
      expect(q.difficulty, p.difficulty);
      expect(q.steps.length, p.steps.length);
      for (var i = 0; i < p.steps.length; i++) {
        expect(q.steps[i].technique, p.steps[i].technique);
        expect(q.steps[i].cell, p.steps[i].cell);
      }
    default:
      expect(q.runtimeType, p.runtimeType);
      expect(a.kind.encodePuzzle(q), a.kind.encodePuzzle(p));
  }
  final (ra, rb) = (a.rivals(), b.rivals());
  expect(rb.length, ra.length);
  for (var i = 0; i < ra.length; i++) {
    expect(rb[i].name, ra[i].name);
    expect(rb[i].moves, ra[i].moves);
    expect(rb[i].timeMs, ra[i].timeMs);
    expect(rb[i].mistakes, ra[i].mistakes);
    expect(rb[i].hints, ra[i].hints);
  }
}

String keyOf(Daily<Object?, Object?> d) =>
    'puzzle1|${d.kind.id}|v1|${d.date}|${d.difficulty.name}';

void main() {
  test('a cache hit is exactly the puzzle generating gives', () async {
    final cache = PuzzleCache(await prefsWith({}));
    for (final kind in kinds) {
      for (var i = 0; i < 6; i++) {
        final date = kind.firstDate.addDays(i * 41 + i);
        for (final difficulty in Difficulty.values) {
          final fresh = Daily(kind, date, difficulty);
          await cache.write(fresh);
          final hit = cache.read(kind, date, difficulty);
          expect(hit, isNotNull, reason: fresh.seed);
          expectSame(fresh, hit!);
        }
      }
    }
  });

  test('a missing entry is null', () async {
    final cache = PuzzleCache(await prefsWith({}));
    expect(cache.read(sudokuKind, launchDate, Difficulty.easy), isNull);
  });

  group('a bad entry is ignored and removed', () {
    final date = launchDate.addDays(3);
    final fresh = Daily(takuzuKind, date, Difficulty.easy);
    final good =
        jsonDecode(
              jsonEncode({
                'seed': fresh.seed,
                'puzzle': takuzuKind.encodePuzzle(fresh.puzzle),
              }),
            )
            as Map<String, dynamic>;

    Map<String, dynamic> changed(void Function(Map<String, dynamic>) edit) {
      final copy = jsonDecode(jsonEncode(good)) as Map<String, dynamic>;
      edit(copy);
      return copy;
    }

    final bad = <String, String>{
      'not JSON': '{[',
      'not an object': '[1]',
      'empty object': '{}',
      'other seed': jsonEncode(changed((m) => m['seed'] = 'dg1|x')),
      'no puzzle': jsonEncode(changed((m) => m.remove('puzzle'))),
      'short board': jsonEncode(
        changed((m) => (m['puzzle']['givens'] as List).removeLast()),
      ),
      'bad digit': jsonEncode(
        changed((m) => (m['puzzle']['givens'] as List)[0] = 7),
      ),
      'wrong type': jsonEncode(
        changed((m) => (m['puzzle']['givens'] as List)[0] = 'a'),
      ),
      'wrong flag': jsonEncode(changed((m) => m['puzzle']['bank'] = 'yes')),
      'unsolvable': jsonEncode(
        changed((m) {
          final givens = m['puzzle']['givens'] as List;
          for (var i = 0; i < givens.length; i++) {
            givens[i] = 0;
          }
        }),
      ),
      'wrong difficulty': jsonEncode({
        'seed': fresh.seed,
        'puzzle': takuzuKind.encodePuzzle(
          Daily(takuzuKind, date, Difficulty.medium).puzzle,
        ),
      }),
    };
    for (final MapEntry(:key, :value) in bad.entries) {
      test(key, () async {
        final cache = PuzzleCache(await prefsWith({keyOf(fresh): value}));
        final prefs = await SharedPreferences.getInstance();
        expect(cache.read(takuzuKind, date, Difficulty.easy), isNull);
        expect(prefs.containsKey(keyOf(fresh)), isFalse);
      });
    }

    test('the good one reads', () async {
      final cache = PuzzleCache(
        await prefsWith({keyOf(fresh): jsonEncode(good)}),
      );
      expectSame(fresh, cache.read(takuzuKind, date, Difficulty.easy)!);
    });
  });

  test('a Lights Out entry with the wrong optimum is ignored', () async {
    final date = launchDate;
    final fresh = Daily(lightsOutKind, date, Difficulty.easy);
    final key = keyOf(fresh);
    final prefs = await prefsWith({});
    final cache = PuzzleCache(prefs);
    final other = fresh.puzzle.optimum == 5 ? 6 : 5;
    expect(fresh.puzzle.optimum, isNot(other));
    await prefs.setString(
      key,
      jsonEncode({
        'seed': fresh.seed,
        'puzzle': {'board': fresh.puzzle.board, 'optimum': other},
      }),
    );
    expect(cache.read(lightsOutKind, date, Difficulty.easy), isNull);
    expect(prefs.containsKey(key), isFalse);
  });

  test('prune drops old, far and misformatted puzzles only', () async {
    final today = launchDate.addDays(20);
    String key(CalendarDate d) => 'puzzle1|sudoku|v1|$d|easy';
    final kept = [
      key(today.addDays(-7)),
      key(today),
      key(today.addDays(1)),
      'result|sudoku|${today.addDays(-30)}|easy',
      'game|sudoku|${today.addDays(-30)}|easy',
      'setting|theme',
    ];
    final dropped = [
      key(today.addDays(-8)),
      key(today.addDays(2)),
      'puzzle1|sudoku|v1|nonsense|easy',
      'puzzle1|sudoku|v1|$today|nope',
      'puzzle1|sudoku|$today|easy',
      'puzzle0|sudoku|v1|$today|easy',
      'puzzle',
    ];
    final prefs = await prefsWith({
      for (final k in [...kept, ...dropped]) k: 'x',
    });
    await PuzzleCache(prefs).prune(today);
    expect(prefs.getKeys(), unorderedEquals(kept));
  });
}
