import 'dart:math';

import 'package:dailygrid/core/crowns.dart';
import 'package:dailygrid/core/crowns_explain.dart';
import 'package:dailygrid/core/crowns_kind.dart';
import 'package:dailygrid/core/grid.dart';
import 'package:dailygrid/core/grid_rules.dart';
import 'package:dailygrid/core/hint.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/sudoku.dart';
import 'package:dailygrid/core/sudoku_explain.dart';
import 'package:dailygrid/core/sudoku_kind.dart';
import 'package:dailygrid/core/takuzu.dart';
import 'package:dailygrid/core/takuzu_kind.dart';
import 'package:dailygrid/core/takuzu_explain.dart';
import 'package:dailygrid/ui/hint_text.dart';
import 'package:dailygrid/ui/app.dart';
import 'package:dailygrid/ui/board_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'brute_sudoku.dart';

typedef Make = GridRules Function(String seed, Difficulty difficulty);

final _kinds = <String, (Make, int)>{
  'sudoku': (
    (seed, d) => sudokuKind.rules(const SudokuV1().generate(seed, d)),
    60,
  ),
  'takuzu': (
    (seed, d) => takuzuKind.rules(const TakuzuV1().generate(seed, d)),
    25,
  ),
  'crowns': (
    (seed, d) => crownsKind.rules(const CrownsV1().generate(seed, d)),
    200,
  ),
};

int _side(int cells) => sqrt(cells).round();

List<int> _sudokuPeers(int cell) => [
  for (var c = 0; c < 81; c++)
    if (c != cell &&
        (c ~/ 9 == cell ~/ 9 ||
            c % 9 == cell % 9 ||
            (c ~/ 27 == cell ~/ 27 && c % 9 ~/ 3 == cell % 9 ~/ 3)))
      c,
];

/// An elimination hint is only shown if the placement needs it: keeping what
/// it removes, the chain of steps no longer reaches that placement.
void _checkNeeded(HintExplanation h, List<int> cells, List<int>? regions) {
  if (h.eliminated.isEmpty) return;
  final reaches = regions == null
      ? sudokuReachesWithout(cells, h)
      : crownsReachesWithout(regions, cells, h);
  expect(reaches, isFalse, reason: '${h.technique} is not needed');
}

/// Checks that the premises of [h] hold on [cells] and force its value.
void _checkPremises(
  HintExplanation h,
  List<int> cells,
  List<int> solution, [
  List<int>? regions,
]) {
  final n = _side(cells.length);
  final target = h.cell;
  final v = h.value;
  expect(cells[target], 0);
  expect(v, solution[target]);
  for (final c in [...h.focus, ...h.evidence]) {
    expect(c, inInclusiveRange(0, cells.length - 1));
  }
  if (h.eliminated.isEmpty) expect(h.evidence, isNot(contains(target)));
  // An elimination step's evidence is the pattern: open cells.
  if (h.eliminated.isEmpty) {
    for (final c in h.evidence) {
      expect(cells[c], isNot(0), reason: 'evidence cell $c is empty');
    }
  }
  final args = h.args;
  switch (h.technique) {
    case 'sudoku.nakedSingle':
      expect(
        h.evidence.toSet().difference(_sudokuPeers(target).toSet()),
        isEmpty,
      );
      expect(
        {for (final c in h.evidence) cells[c]},
        {
          for (var d = 1; d <= 9; d++)
            if (d != v) d,
        },
      );
    case 'sudoku.hiddenSingle':
      expect(h.focus, contains(target));
      expect(h.focus, hasLength(9));
      expect(h.focus.where((c) => cells[c] == v), isEmpty);
      final empties = [
        for (final c in h.focus)
          if (c != target && cells[c] == 0) c,
      ];
      for (final c in empties) {
        expect(
          _sudokuPeers(c).any((p) => h.evidence.contains(p) && cells[p] == v),
          isTrue,
          reason: 'cell $c could still hold $v',
        );
      }
      for (final e in h.evidence) {
        expect(cells[e], v);
        expect(empties.any((c) => _sudokuPeers(c).contains(e)), isTrue);
      }
    case 'sudoku.beyond':
    case 'crowns.beyond':
      // Only the answer is checked above; no reasoning is claimed.
      expect(h.focus, isEmpty);
      expect(h.eliminated, isEmpty);
    case 'sudoku.pointing' ||
        'sudoku.claiming' ||
        'sudoku.nakedPair' ||
        'sudoku.nakedTriple':
      final cand = _sudokuCands(cells);
      // It is a step, and no single was there to be placed instead.
      expect(_sudokuSingle(cells, cand), isFalse);
      expect(h.eliminated, isNotEmpty);
      expect(h.evidence, isNotEmpty);
      for (final c in h.evidence) {
        expect(cells[c], 0);
      }
      for (final c in h.eliminated) {
        expect(cells[c], 0);
        expect(h.evidence, isNot(contains(c)));
      }
      final digits = (args['digits']! as String).split(', ').map(int.parse);
      var mask = 0;
      for (final d in digits) {
        mask |= 1 << (d - 1);
      }
      for (final c in h.eliminated) {
        expect(cand[c] & mask, isNot(0), reason: 'nothing to remove at $c');
        expect(mask & (1 << (solution[c] - 1)), 0, reason: 'unsound at $c');
      }
      switch (h.technique) {
        case 'sudoku.pointing' || 'sudoku.claiming':
          expect(digits, hasLength(1));
          final d = digits.first;
          final holders = [
            for (final c in h.focus)
              if (cells[c] == 0 && cand[c] & mask != 0) c,
          ];
          expect(h.evidence, holders);
          expect(holders.length, greaterThan(1));
          final line =
              holders.every((c) => c ~/ 9 == holders.first ~/ 9) ||
              holders.every((c) => c % 9 == holders.first % 9);
          final box = holders.every(
            (c) =>
                c ~/ 27 == holders.first ~/ 27 &&
                c % 9 ~/ 3 == holders.first % 9 ~/ 3,
          );
          expect(h.technique == 'sudoku.pointing' ? line : box, isTrue);
          final inLine = [
            for (final c in h.eliminated)
              holders.every((x) => x ~/ 9 == c ~/ 9) ||
                  holders.every((x) => x % 9 == c % 9),
          ];
          for (final c in h.eliminated) {
            if (h.technique == 'sudoku.pointing') {
              expect(inLine.every((x) => x), isTrue);
              expect(h.focus, isNot(contains(c)));
            } else {
              expect(
                c ~/ 27 == holders.first ~/ 27 &&
                    c % 9 ~/ 3 == holders.first % 9 ~/ 3,
                isTrue,
              );
              expect(h.focus, isNot(contains(c)));
            }
            expect(cand[c] & (1 << (d - 1)), isNot(0));
          }
        default:
          final k = h.technique == 'sudoku.nakedPair' ? 2 : 3;
          expect(h.evidence, hasLength(k));
          expect(digits, hasLength(k));
          var union = 0;
          for (final c in h.evidence) {
            expect(cand[c] & ~mask, 0, reason: 'cell $c has other digits');
            union |= cand[c];
          }
          expect(union, mask);
          for (final c in h.eliminated) {
            expect(h.focus, contains(c));
          }
      }
    case 'crowns.confinement' || 'crowns.group':
      final n2 = n;
      bool rules2(int a, int b) =>
          a ~/ n2 == b ~/ n2 ||
          a % n2 == b % n2 ||
          regions![a] == regions[b] ||
          ((a ~/ n2 - b ~/ n2).abs() <= 1 && (a % n2 - b % n2).abs() <= 1);
      final crowns = [
        for (var i = 0; i < cells.length; i++)
          if (cells[i] == 1) i,
      ];
      bool isOpen(int c) => cells[c] == 0 && !crowns.any((q) => rules2(q, c));
      expect(h.evidence, isNotEmpty);
      expect(h.evidence.every(isOpen), isTrue);
      expect(h.eliminated, isNotEmpty);
      for (final c in h.eliminated) {
        expect(isOpen(c), isTrue);
        expect(solution[c], 0, reason: 'unsound: $c holds a crown');
        expect(h.evidence, isNot(contains(c)));
      }
      if (h.technique == 'crowns.confinement') {
        expect(h.evidence, [
          for (final c in h.focus)
            if (isOpen(c)) c,
        ]);
        for (final c in h.eliminated) {
          expect(h.focus, isNot(contains(c)));
          expect(h.evidence.every((e) => rules2(e, c)), isTrue);
        }
      } else {
        final kinds = ['row', 'column', 'region'];
        int at(String kind, int c) => switch (kind) {
          'row' => c ~/ n2,
          'column' => c % n2,
          _ => regions![c],
        };
        final a = args['unit']! as String;
        final b = args['other']! as String;
        expect(kinds, containsAll([a, b]));
        final chosen = (args['indices']! as String)
            .split(',')
            .map(int.parse)
            .toSet();
        final touched = (args['otherIndices']! as String)
            .split(',')
            .map(int.parse)
            .toSet();
        expect(chosen.length, touched.length);
        expect(
          {for (final c in h.evidence) at(a, c)}.difference(chosen),
          isEmpty,
        );
        expect({for (final c in h.evidence) at(b, c)}, touched);
        for (final u in chosen) {
          expect([
            for (var c = 0; c < cells.length; c++)
              if (at(a, c) == u && cells[c] == 1) c,
          ], isEmpty);
        }
        for (final c in h.eliminated) {
          expect(touched, contains(at(b, c)));
          expect(chosen.contains(at(a, c)), isFalse);
        }
      }
    case 'takuzu.pairs' ||
        'takuzu.sandwich' ||
        'takuzu.balance' ||
        'takuzu.uniqueLines' ||
        'takuzu.elimination':
      final rows = args['unit'] == 'row';
      final index = args['index']! as int;
      final line = [
        for (var i = 0; i < n; i++) rows ? index * n + i : i * n + index,
      ];
      expect(h.focus, line);
      expect(line, contains(target));
      final at = line.indexOf(target);
      final other = 3 - v;
      switch (h.technique) {
        case 'takuzu.pairs':
          expect(h.evidence, hasLength(2));
          final positions = h.evidence.map(line.indexOf).toList()..sort();
          expect(positions.every((p) => p >= 0), isTrue);
          expect(positions[1] - positions[0], 1);
          expect(positions[0] == at + 1 || positions[1] == at - 1, isTrue);
          expect(h.evidence.map((c) => cells[c]), everyElement(other));
        case 'takuzu.sandwich':
          expect(h.evidence.map(line.indexOf).toList()..sort(), [
            at - 1,
            at + 1,
          ]);
          expect(h.evidence.map((c) => cells[c]), everyElement(other));
        case 'takuzu.balance':
          expect(h.evidence.every(line.contains), isTrue);
          expect(h.evidence, hasLength(n ~/ 2));
          expect(h.evidence.map((c) => cells[c]), everyElement(other));
          expect(line.where((c) => cells[c] == other), hasLength(n ~/ 2));
        case 'takuzu.uniqueLines':
          final twin = args['twin']! as int;
          expect(twin, isNot(index));
          final twinLine = [
            for (var i = 0; i < n; i++) rows ? twin * n + i : i * n + twin,
          ];
          expect(twinLine.every(h.evidence.contains), isTrue);
          expect(twinLine.every((c) => cells[c] != 0), isTrue);
          final open = [
            for (var i = 0; i < n; i++)
              if (cells[line[i]] == 0) i,
          ];
          expect(open, hasLength(2));
          for (var i = 0; i < n; i++) {
            if (!open.contains(i)) {
              expect(cells[line[i]], cells[twinLine[i]]);
            }
          }
          // Filling the other way round would copy the finished line.
          expect(cells[twinLine[at]], other);
          expect(cells[twinLine[open.firstWhere((i) => i != at)]], v);
        case 'takuzu.elimination':
          expect(h.evidence.toSet(), {
            for (final c in line)
              if (cells[c] != 0) c,
          });
          final trial = [for (final c in line) cells[c]];
          trial[at] = other;
          expect(trial.where((x) => x == other).length, n ~/ 2);
          for (var i = 0; i < n; i++) {
            if (trial[i] == 0) trial[i] = v;
          }
          var triple = false;
          for (var i = 2; i < n; i++) {
            if (trial[i] == trial[i - 1] && trial[i] == trial[i - 2]) {
              triple = true;
            }
          }
          expect(triple, isTrue);
      }
    case 'crowns.single':
      expect(h.focus, contains(target));
      expect(h.focus.any((c) => cells[c] == 1), isFalse);
      expect(h.evidence.every((c) => cells[c] == 1), isTrue);
      for (final c in h.focus) {
        if (c == target) continue;
        expect(
          h.evidence.any(
            (e) =>
                e ~/ n == c ~/ n ||
                e % n == c % n ||
                ((e ~/ n - c ~/ n).abs() <= 1 && (e % n - c % n).abs() <= 1) ||
                regions![e] == regions[c],
          ),
          isTrue,
          reason: 'cell $c is not ruled out',
        );
      }
    default:
      fail('no check for ${h.technique}');
  }
}

/// Candidates of every empty cell from the digits of its peers, independent of
/// the code under test.
List<int> _sudokuCands(List<int> cells) => [
  for (var c = 0; c < 81; c++)
    if (cells[c] != 0)
      0
    else
      _sudokuPeers(
        c,
      ).fold(0x1ff, (m, p) => cells[p] == 0 ? m : m & ~(1 << (cells[p] - 1))),
];

/// Whether a naked or hidden single exists on [cand].
bool _sudokuSingle(List<int> cells, List<int> cand) {
  int count(int m) => [
    for (var d = 0; d < 9; d++)
      if (m & (1 << d) != 0) d,
  ].length;
  for (var c = 0; c < 81; c++) {
    if (cells[c] == 0 && count(cand[c]) == 1) return true;
  }
  final units = [
    for (var i = 0; i < 9; i++) [for (var j = 0; j < 9; j++) i * 9 + j],
    for (var i = 0; i < 9; i++) [for (var j = 0; j < 9; j++) j * 9 + i],
    for (var b = 0; b < 9; b++)
      [
        for (var j = 0; j < 9; j++)
          (b ~/ 3 * 3 + j ~/ 3) * 9 + b % 3 * 3 + j % 3,
      ],
  ];
  for (final unit in units) {
    for (var d = 0; d < 9; d++) {
      if (unit.any((c) => cells[c] == d + 1)) continue;
      if (unit.where((c) => cells[c] == 0 && cand[c] & (1 << d) != 0).length ==
          1) {
        return true;
      }
    }
  }
  return false;
}

void main() {
  _clashTests();
  final fallbacks = <String, List<int>>{};
  for (final MapEntry(key: name, value: (make, seeds)) in _kinds.entries) {
    for (final difficulty in Difficulty.values) {
      test(
        '$name ${difficulty.name}: explained steps solve it, each true',
        () {
          final techniques = <String, int>{};
          for (var seed = 0; seed < seeds; seed++) {
            final random = Random(seed);
            final rules = make('explain|$seed', difficulty);
            var steps = 0;
            while (!rules.solved) {
              // Some correct entries of the player's own, for varied boards.
              if (random.nextInt(3) == 0) {
                final open = [
                  for (var c = 0; c < rules.cells.length; c++)
                    if (rules.cells[c] == 0 && !rules.isLocked(c)) c,
                ];
                if (open.length > 1) {
                  final c = open[random.nextInt(open.length)];
                  if (rules.solution[c] != 0) {
                    rules.apply(GridMove.enter(c, rules.solution[c]));
                    if (rules.solved) break;
                  }
                }
              }
              final before = List.of(rules.cells);
              final h = rules.explainHint();
              expect(h, isNotNull);
              expect(rules.cells, before, reason: 'explaining changes nothing');
              h!;
              expect(h.kind, HintKind.place);
              // The cell is the next one logic can fill in, which need not be
              // the frozen solver's pick; _checkPremises checks it is true.
              expect(rules.nextHint(before), isNotNull);
              expect(h.technique, isNot('logic'), reason: 'unexplained');
              techniques[h.technique] = (techniques[h.technique] ?? 0) + 1;
              final tally = fallbacks.putIfAbsent(name, () => [0, 0]);
              tally[1]++;
              if (h.technique.endsWith('.beyond')) tally[0]++;
              _checkPremises(
                h,
                before,
                rules.solution,
                rules is CrownsRules ? rules.regions : null,
              );
              if (name != 'takuzu') {
                _checkNeeded(
                  h,
                  before,
                  rules is CrownsRules ? rules.regions : null,
                );
              }
              expect(rules.fillHint(h), MoveResult.applied);
              expect(rules.cells[h.cell], rules.solution[h.cell]);
              expect(rules.isHinted(h.cell), isTrue);
              expect(rules.fillHint(h), MoveResult.ignored);
              steps++;
            }
            expect(steps, greaterThan(0));
            for (var c = 0; c < rules.cells.length; c++) {
              expect(rules.cells[c], rules.solution[c]);
            }
          }
          // ignore: avoid_print
          print('$name ${difficulty.name}: $techniques');
        },
        timeout: const Timeout(Duration(minutes: 3)),
      );
    }

    test(
      '$name: a wrong entry is explained as a conflict, never overwritten',
      () {
        for (var seed = 0; seed < 3; seed++) {
          final rules = make('conflict|$seed', Difficulty.medium);
          final open = [
            for (var c = 0; c < rules.cells.length; c++)
              if (!rules.isGiven(c) &&
                  (name != 'crowns' || rules.solution[c] == 0))
                c,
          ];
          final cell = open[seed * 3 % open.length];
          final wrong = name == 'crowns'
              ? 1
              : rules.solution[cell] % (name == 'sudoku' ? 9 : 2) + 1;
          rules.apply(GridMove.enter(cell, wrong));
          expect(rules.isWrong(cell), isTrue);
          final before = List.of(rules.cells);
          final h = rules.explainHint()!;
          expect(h.kind, HintKind.conflict);
          expect(h.technique, 'conflict');
          expect(h.cell, cell);
          expect(h.value, wrong);
          expect(h.args['clash'], h.evidence.isNotEmpty);
          for (final e in h.evidence) {
            expect(rules.cells[e], isNot(0));
          }
          expect(rules.cells, before);
          expect(rules.fillHint(h), MoveResult.ignored);
          // A stale place hint cannot overwrite it either.
          expect(
            rules.fillHint(
              HintExplanation(
                technique: 'x',
                kind: HintKind.place,
                cell: cell,
                value: rules.solution[cell],
              ),
            ),
            MoveResult.ignored,
          );
          expect(rules.cells, before);
          // The plain hint move is untouched: it still fills.
          expect(rules.apply(const GridMove.hint()), MoveResult.hint);
        }
      },
    );
  }

  test('sudoku: sparse boards use the elimination steps, each true', () {
    final counts = <String, int>{};
    for (var seed = 0; seed < 150; seed++) {
      final random = Random(seed);
      final solution = const SudokuV1()
          .generate('sparse|$seed', Difficulty.hard)
          .solution;
      // Take givens away while the solution stays the only one.
      final board = List.of(solution);
      final order = List.generate(81, (i) => i)..shuffle(random);
      for (final c in order) {
        if (board.where((x) => x != 0).length <= 24) break;
        final keep = board[c];
        board[c] = 0;
        if (bruteSudoku(board).$1 != 1) board[c] = keep;
      }
      while (board.contains(0)) {
        final h = explainSudoku(board);
        if (h == null) {
          // Beyond all logic, which needs guessing: nothing to explain.
          counts['stuck'] = (counts['stuck'] ?? 0) + 1;
          break;
        }
        counts[h.technique] = (counts[h.technique] ?? 0) + 1;
        _checkPremises(h, List.of(board), solution);
        _checkNeeded(h, List.of(board), null);
        if (h.eliminated.isNotEmpty) {
          counts['needed'] = (counts['needed'] ?? 0) + 1;
        }
        board[h.cell] = h.value;
      }
    }
    // ignore: avoid_print
    print('sparse sudoku: $counts');
    expect(counts.keys, contains('sudoku.pointing'));
  });

  tearDownAll(() {
    fallbacks.forEach((name, t) {
      // ignore: avoid_print
      print(
        '$name: fallback (no explained technique) ${t[0]} of ${t[1]} hints',
      );
    });
  });

  test('a crown that touches another is a conflict citing it', () {
    final puzzle = const CrownsV1().generate('touch', Difficulty.easy);
    final rules = crownsKind.rules(puzzle);
    final n = puzzle.size;
    final crown = puzzle.solution.indexOf(1);
    rules.apply(GridMove.enter(crown, 1));
    final next = crown % n + 1 < n ? crown + 1 : crown - 1;
    rules.apply(GridMove.enter(next, 1));
    final h = rules.explainHint()!;
    expect(h.kind, HintKind.conflict);
    expect(h.cell, next);
    expect(h.evidence, [crown]);
  });

  test('Sudoku conflict cites the equal peer', () {
    final puzzle = const SudokuV1().generate('dup', Difficulty.easy);
    final rules = sudokuKind.rules(puzzle);
    final given = puzzle.givens.indexWhere((g) => g != 0);
    final peer = _sudokuPeers(given).firstWhere((c) => puzzle.givens[c] == 0);
    rules.apply(GridMove.enter(peer, puzzle.givens[given]));
    final h = rules.explainHint()!;
    expect(h.kind, HintKind.conflict);
    expect(h.evidence, contains(given));
  });
}

void _clashTests() {
  test('a wrong entry keeps its wrong look under a hint highlight', () {
    final colors = dailygridTheme(Brightness.light).colorScheme;
    final wrong = cellLook(colors, wrong: true);
    for (final (focus, evidence) in [
      (true, false),
      (false, true),
      (true, true),
    ]) {
      final look = cellLook(
        colors,
        wrong: true,
        hintFocus: focus,
        hintEvidence: evidence,
      );
      expect(look.background, wrong.background);
      expect(look.foreground, wrong.foreground);
    }
    final crowns = crownsLook(colors, 1, wrong: true);
    final under = crownsLook(colors, 1, wrong: true, hintEvidence: true);
    expect(under.background, crowns.background);
    expect(under.foreground, crowns.foreground);
  });

  group('takuzuClashes', () {
    test('three in a row', () {
      final board = List.filled(36, 0)
        ..[0] = 1
        ..[1] = 1
        ..[2] = 1;
      expect(takuzuClashes(board, 2), [0, 1]);
    });

    test('a symbol over half of its line cites all of it', () {
      // Row 0: 1 1 2 1 1 _, four of the symbol 1, never three in a row.
      final board = List.filled(36, 0)
        ..[0] = 1
        ..[1] = 1
        ..[2] = 2
        ..[3] = 1
        ..[4] = 1;
      expect(takuzuClashes(board, 4), [0, 1, 3]);
      // Within its share it clashes with nothing.
      board[4] = 0;
      board[5] = 2;
      expect(takuzuClashes(board, 3), isEmpty);
    });

    test('a finished line equal to another cites both', () {
      final line = [1, 2, 1, 2, 2, 1];
      final board = List.filled(36, 0);
      for (var i = 0; i < 6; i++) {
        board[i] = line[i];
        board[6 + i] = line[i];
      }
      expect(takuzuClashes(board, 5), [
        for (var i = 0; i < 12; i++)
          if (i != 5) i,
      ]);
      // The same for columns.
      final cols = List.filled(36, 0);
      for (var i = 0; i < 6; i++) {
        cols[i * 6] = line[i];
        cols[i * 6 + 1] = line[i];
      }
      expect(
        takuzuClashes(cols, 30),
        [
          for (var i = 0; i < 6; i++) ...[i * 6, i * 6 + 1],
        ]..remove(30),
      );
    });
  });

  test(
    '"breaks no rule yet" is only said of a conflict known to have none',
    () {
      HintExplanation conflict(Map<String, Object> args) => HintExplanation(
        technique: 'conflict',
        kind: HintKind.conflict,
        cell: 0,
        value: 1,
        args: {'size': 6, ...args},
      );
      expect(
        hintWords(conflict({'clash': false})).body,
        contains('no rule yet'),
      );
      expect(
        hintWords(conflict({'clash': true})).body,
        isNot(contains('no rule')),
      );
      expect(hintWords(conflict({})).body, isNot(contains('no rule')));
    },
  );
}
