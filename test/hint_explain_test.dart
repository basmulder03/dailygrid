import 'dart:math';

import 'package:dailygrid/core/bridges.dart';
import 'package:dailygrid/core/bridges_explain.dart';
import 'package:dailygrid/core/bridges_kind.dart';
import 'package:dailygrid/core/crowns.dart';
import 'package:dailygrid/core/crowns_explain.dart';
import 'package:dailygrid/core/crowns_kind.dart';
import 'package:dailygrid/core/grid.dart';
import 'package:dailygrid/core/grid_rules.dart';
import 'package:dailygrid/core/hint.dart';
import 'package:dailygrid/core/mines.dart';
import 'package:dailygrid/core/mines_explain.dart';
import 'package:dailygrid/core/mines_kind.dart';
import 'package:dailygrid/core/mines_solver.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/sudoku.dart';
import 'package:dailygrid/core/sudoku_explain.dart';
import 'package:dailygrid/core/sudoku_kind.dart';
import 'package:dailygrid/core/takuzu.dart';
import 'package:dailygrid/core/takuzu_kind.dart';
import 'package:dailygrid/core/takuzu_explain.dart';
import 'package:dailygrid/l10n/gen/app_localizations.dart';
import 'package:dailygrid/ui/hint_text.dart';
import 'package:dailygrid/ui/app.dart';
import 'package:dailygrid/ui/board_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'brute_bridges.dart';
import 'brute_crowns.dart';
import 'brute_mines.dart';
import 'brute_sudoku.dart';
import 'brute_takuzu.dart';

final _l10n = lookupAppLocalizations(const Locale('en'));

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

/// The unique solution of the puzzle on [cells], by brute force in code that
/// shares nothing with the explanations (see the brute_*.dart files).
List<int> _bruteSolution(List<int> cells, List<int>? regions, bool takuzu) {
  final (count, solution) = regions != null
      ? bruteCrowns(regions, _side(cells.length))
      : takuzu
      ? bruteTakuzu(cells, _side(cells.length))
      : bruteSudoku(cells);
  expect(count, 1, reason: 'the puzzle has exactly one solution');
  return solution!;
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
  expect(target, inInclusiveRange(0, cells.length - 1));
  for (final c in [...h.focus, ...h.evidence, ...h.eliminated]) {
    expect(c, inInclusiveRange(0, cells.length - 1));
  }
  // Eliminated cells are empty, and only listed once.
  for (final c in h.eliminated) {
    expect(cells[c], 0, reason: 'eliminated cell $c is filled');
  }
  expect(h.eliminated.toSet(), hasLength(h.eliminated.length));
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
        // Nothing the pattern rules out is left out, and no crown is in it.
        expect(h.eliminated.toSet(), {
          for (var c = 0; c < cells.length; c++)
            if (isOpen(c) &&
                !h.focus.contains(c) &&
                h.evidence.every((e) => rules2(e, c)))
              c,
        });
        expect(h.focus.any((c) => cells[c] == 1), isFalse);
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
        // Every other open cell of the touched units loses its crown option.
        expect(h.eliminated.toSet(), {
          for (var c = 0; c < cells.length; c++)
            if (isOpen(c) &&
                touched.contains(at(b, c)) &&
                !h.evidence.contains(c))
              c,
        });
        // The chosen units hold exactly as many units of the other kind.
        expect(touched, hasLength(chosen.length));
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

/// Sentences that claim more than the steps' premises give.
void _checkWords(HintExplanation h) {
  final body = hintWords(_l10n, h).body;
  for (final claim in ['without this step', 'cannot be found', 'marked']) {
    expect(body, isNot(contains(claim)), reason: '${h.technique}: $claim');
  }
}

/// Sudoku boards (81 cells, one solution) whose first available elimination,
/// once pointing, claiming and naked pairs are put aside, is a naked triple.
/// Found by playing sparse hard puzzles forward with the simplest steps.
const _tripleBoards = [
  '8,1,5,0,3,2,0,0,0,6,0,0,8,0,9,0,0,5,2,0,9,1,6,5,0,0,0,3,5,0,0,8,0,0,0,6,9,0,0,5,0,0,8,3,7,0,0,8,3,9,0,0,5,0,0,9,0,6,0,4,0,0,0,0,8,0,0,0,3,0,0,0,5,0,3,9,1,8,7,0,2',
  '7,6,0,9,0,0,0,0,0,8,0,0,6,7,0,9,0,0,0,0,4,8,0,0,6,7,1,0,2,0,0,0,6,7,9,0,1,7,6,5,0,9,0,0,3,0,4,0,0,0,0,1,6,0,4,0,0,0,6,0,3,8,9,6,0,0,0,3,0,0,0,7,0,0,7,4,9,0,5,1,6',
];

/// Crowns boards (regions, crowns placed) of 8x8 whose first available
/// elimination, once confinement is put aside, is a group.
const _groupBoards = [
  (
    '4,3,1,1,1,1,1,1,4,3,1,3,3,3,1,5,4,3,3,3,3,5,1,5,4,4,4,6,3,5,1,5,4,4,4,6,3,5,5,5,2,6,6,6,3,7,7,5,6,6,7,7,7,7,0,0,6,6,6,7,7,7,7,0',
    '0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0',
  ),
  (
    '2,4,4,4,6,6,0,6,2,2,2,4,4,6,6,6,2,6,6,6,6,6,6,6,2,2,2,2,1,1,6,5,3,2,1,1,1,6,6,5,1,1,1,1,6,6,5,5,1,1,1,1,5,5,5,5,1,1,1,7,7,5,5,5',
    '0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0',
  ),
];

void main() {
  _clashTests();
  _bridgesTests();
  _minesTests();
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
            final regions = rules is CrownsRules ? rules.regions : null;
            final oracle = _bruteSolution(
              rules.cells,
              regions,
              name == 'takuzu',
            );
            expect(oracle, rules.solution);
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
              _checkPremises(h, before, oracle, regions);
              _checkWords(h);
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

  for (final difficulty in Difficulty.values) {
    test('sudoku ${difficulty.name}: sparse boards use the elimination steps, '
        'each true', () {
      final counts = <String, int>{};
      for (var seed = 0; seed < 60; seed++) {
        final random = Random(seed);
        final puzzle = const SudokuV1().generate('sparse|$seed', difficulty);
        // Take givens away while the solution stays the only one.
        final board = List.of(puzzle.solution);
        final order = List.generate(81, (i) => i)..shuffle(random);
        for (final c in order) {
          if (board.where((x) => x != 0).length <= 24) break;
          final keep = board[c];
          board[c] = 0;
          if (bruteSudoku(board).$1 != 1) board[c] = keep;
        }
        final solution = _bruteSolution(board, null, false);
        while (board.contains(0)) {
          final h = explainSudoku(board);
          if (h == null) {
            // Beyond all logic, which needs guessing: nothing to explain.
            counts['stuck'] = (counts['stuck'] ?? 0) + 1;
            break;
          }
          counts[h.technique] = (counts[h.technique] ?? 0) + 1;
          _checkPremises(h, List.of(board), solution);
          _checkWords(h);
          board[h.cell] = h.value;
        }
      }
      // ignore: avoid_print
      print('sparse sudoku ${difficulty.name}: $counts');
      if (difficulty == Difficulty.hard) {
        expect(counts.keys, contains('sudoku.pointing'));
      }
    }, timeout: const Timeout(Duration(minutes: 3)));

    test(
      'crowns ${difficulty.name}: boards with any few crowns, each true',
      () {
        final counts = <String, int>{};
        for (var seed = 0; seed < 60; seed++) {
          final random = Random(seed);
          final puzzle = const CrownsV1().generate('few|$seed', difficulty);
          final regions = puzzle.regions;
          final solution = _bruteSolution(
            List.filled(regions.length, 0),
            regions,
            false,
          );
          expect(solution, puzzle.solution);
          final crowns = [
            for (var c = 0; c < solution.length; c++)
              if (solution[c] == 1) c,
          ];
          for (var t = 0; t < 8; t++) {
            final board = List.filled(regions.length, 0);
            crowns.shuffle(random);
            for (final c in crowns.take(random.nextInt(puzzle.size - 1))) {
              board[c] = 1;
            }
            final h = explainCrowns(regions, board)!;
            counts[h.technique] = (counts[h.technique] ?? 0) + 1;
            _checkPremises(h, board, solution, regions);
            _checkWords(h);
          }
        }
        // ignore: avoid_print
        print('few crowns ${difficulty.name}: $counts');
      },
    );
  }

  // On generated boards a simpler step is nearly always still there, so these
  // two techniques are reached by asking for them (skip) on boards found by
  // searching, kept here as they are.
  test('sudoku: a naked triple step, reached on purpose, is true', () {
    for (final line in _tripleBoards) {
      final board = line.split(',').map(int.parse).toList();
      final solution = _bruteSolution(board, null, false);
      final h = explainSudoku(
        board,
        skip: {'pointing', 'claiming', 'nakedPair'},
      )!;
      expect(h.technique, 'sudoku.nakedTriple');
      expect(h.eliminated, isNotEmpty);
      _checkPremises(h, board, solution);
      _checkWords(h);
      // Skipping nothing, the app still tells a true (simpler) step.
      _checkPremises(explainSudoku(board)!, board, solution);
    }
  });

  test('crowns: a group step, reached on purpose, is true', () {
    for (final (regionList, boardList) in _groupBoards) {
      final regions = regionList.split(',').map(int.parse).toList();
      final board = boardList.split(',').map(int.parse).toList();
      final solution = _bruteSolution(
        List.filled(regions.length, 0),
        regions,
        false,
      );
      for (var c = 0; c < board.length; c++) {
        if (board[c] == 1) expect(solution[c], 1);
      }
      final h = explainCrowns(regions, board, skip: {'confinement'})!;
      expect(h.technique, 'crowns.group');
      _checkPremises(h, board, solution, regions);
      _checkWords(h);
      _checkPremises(explainCrowns(regions, board)!, board, solution, regions);
    }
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

  test('a wrong Takuzu entry is called by the digit on the board', () {
    final puzzle = const TakuzuV1().generate('words', Difficulty.easy);
    final rules = takuzuKind.rules(puzzle);
    final cell = puzzle.givens.indexOf(0);
    final wrong = 3 - puzzle.solution[cell];
    rules.apply(GridMove.enter(cell, wrong));
    expect(
      hintWords(_l10n, rules.explainHint()!).body,
      startsWith('The ${wrong - 1} in row '),
    );
  });

  test('a wrong Crowns entry is called a crown', () {
    final puzzle = const CrownsV1().generate('words', Difficulty.easy);
    final rules = crownsKind.rules(puzzle);
    rules.apply(GridMove.enter(puzzle.solution.indexOf(0), 1));
    expect(
      hintWords(_l10n, rules.explainHint()!).body,
      startsWith('The crown in row '),
    );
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
        hintWords(_l10n, conflict({'clash': false})).body,
        contains('no rule yet'),
      );
      expect(
        hintWords(_l10n, conflict({'clash': true})).body,
        isNot(contains('no rule')),
      );
      expect(hintWords(_l10n, conflict({})).body, isNot(contains('no rule')));
    },
  );
}

/// Checks a Bridges place hint on [board] against brute force and against the
/// reason its text gives, in code that shares nothing with lib/.
void _checkBridges(
  HintExplanation h,
  BridgesMap map,
  List<int> board,
  Map<Line, int> solution,
) {
  final size = map.size;
  final cells = map.cells;
  final numbers = map.numbers;
  final lines = bruteLines(size, cells);
  final have = {
    for (var e = 0; e < map.edges.length; e++) map.edges[e]: board[e],
  };
  final target = map.edges[h.args['edge']! as int];
  final atLeast = h.args['atLeast']! as int;
  final here = h.cell;
  expect([target.$1, target.$2], contains(here));
  final there = target.$1 == here ? target.$2 : target.$1;
  expect(h.value, atLeast);
  expect(atLeast, greaterThan(have[target]!));
  expect(atLeast, lessThanOrEqualTo(solution[target]!));
  // The places the text names.
  expect(h.args['row'], cells[here] ~/ size);
  expect(h.args['column'], cells[here] % size);
  expect(h.args['toRow'], cells[there] ~/ size);
  expect(h.args['toColumn'], cells[there] % size);

  // Necessity: no solution keeps the board and has fewer on that line.
  expect(
    bruteBridges(
      size,
      cells,
      numbers,
      least: have,
      most: {target: atLeast - 1},
    ).$1,
    0,
    reason: '${h.technique}: the line need not have $atLeast',
  );

  int at(int island) => [
    for (final l in lines)
      if (l.$1 == island || l.$2 == island) have[l]!,
  ].fold(0, (a, b) => a + b);
  int need(int island) => numbers[island] - at(island);
  bool shut(Line l) =>
      need(l.$1) <= 0 ||
      need(l.$2) <= 0 ||
      lines.any((o) => o != l && have[o]! > 0 && bruteCross(size, cells, l, o));

  // Whether [total] bridges on [l] finish a group that is not everything.
  bool closes(Line l, int total) {
    final group = {l.$1, l.$2};
    for (var grew = true; grew;) {
      grew = false;
      for (final o in lines) {
        if (have[o]! > 0 && group.contains(o.$1) != group.contains(o.$2)) {
          group.addAll([o.$1, o.$2]);
          grew = true;
        }
      }
    }
    return group.length < cells.length &&
        group.every(
          (i) => need(i) == (i == l.$1 || i == l.$2 ? total - have[l]! : 0),
        );
  }

  /// How many more bridges [l] takes under the limits the text of [level]
  /// states.
  int room(Line l, int level) {
    if (shut(l)) return 0;
    var top = 2;
    if (level >= 2) {
      top = [top, have[l]! + need(l.$1), have[l]! + need(l.$2)].reduce(min);
      if (numbers[l.$1] == 1 && numbers[l.$2] == 1) top = 0;
      if (numbers[l.$1] == 2 && numbers[l.$2] == 2) top = min(top, 1);
    }
    if (level >= 3) {
      for (var t = max(have[l]!, 1); t <= top; t++) {
        if (closes(l, t)) {
          top = t - 1;
          break;
        }
      }
    }
    return max(0, top - have[l]!);
  }

  switch (h.technique) {
    case 'bridges.count' || 'bridges.capacity' || 'bridges.group':
      final level = switch (h.technique) {
        'bridges.count' => 1,
        'bridges.capacity' => 2,
        _ => 3,
      };
      final others = [
        for (final l in lines)
          if (l != target && (l.$1 == here || l.$2 == here)) room(l, level),
      ].fold(0, (a, b) => a + b);
      expect(h.args['number'], numbers[here]);
      expect(h.args['need'], need(here));
      expect(h.args['others'], others);
      expect(atLeast, have[target]! + need(here) - others);
    case 'bridges.cut':
      final side = h.focus.toSet();
      expect(side, contains(here));
      expect(side, isNot(contains(there)));
      expect(atLeast, 1);
      // No other line between the two sides is still open.
      for (final l in lines) {
        if (l == target || side.contains(l.$1) == side.contains(l.$2)) {
          continue;
        }
        expect(have[l], 0);
        expect(room(l, 3), 0, reason: 'line $l is open too');
        expect(
          bruteBridges(size, cells, numbers, least: {...have, l: 1}).$1,
          0,
        );
      }
    default:
      fail('unexplained: ${h.technique}');
  }
}

void _bridgesTests() {
  for (final difficulty in Difficulty.values) {
    test('bridges ${difficulty.name}: explained steps solve it, each true', () {
      final techniques = <String, int>{};
      for (var seed = 0; seed < 60; seed++) {
        final random = Random(seed);
        final puzzle = const BridgesV1().generate('explain|$seed', difficulty);
        final map = puzzle.map;
        final rules = bridgesKind.rules(puzzle);
        final (count, oracle) = bruteBridges(map.size, map.cells, map.numbers);
        expect(count, 1);
        var steps = 0;
        while (!rules.solved) {
          // Some correct bridges of the player's own, for varied boards.
          if (random.nextInt(3) == 0) {
            final e = random.nextInt(map.edges.length);
            if (puzzle.solution[e] > rules.bridges[e]) {
              rules.apply(BridgeMove(e, puzzle.solution[e]));
              if (rules.solved) break;
            }
          }
          final before = List.of(rules.bridges);
          final h = rules.explainHint()!;
          expect(rules.bridges, before, reason: 'explaining changes nothing');
          expect(h.kind, HintKind.place);
          techniques[h.technique] = (techniques[h.technique] ?? 0) + 1;
          _checkBridges(h, map, before, oracle!);
          _checkWords(h);
          expect(hintWords(_l10n, h).body, contains('must'));
          expect(rules.fillHint(h), MoveResult.applied);
          expect(rules.fillHint(h), MoveResult.ignored);
          expect(++steps, lessThan(200));
        }
      }
      // ignore: avoid_print
      print('bridges ${difficulty.name}: $techniques');
      expect(techniques, contains('bridges.count'));
      if (difficulty == Difficulty.medium) {
        expect(techniques, contains('bridges.capacity'));
      }
      if (difficulty == Difficulty.hard) {
        expect(techniques, contains('bridges.cut'));
        expect(techniques, contains('bridges.group'));
      }
    });
  }

  test('bridges: too many bridges is a conflict, and nothing changes', () {
    final puzzle = const BridgesV1().generate('conflict', Difficulty.easy);
    final rules = bridgesKind.rules(puzzle);
    final e = puzzle.solution.indexWhere((n) => n < 2);
    final count = puzzle.solution[e] + 1;
    rules.apply(BridgeMove(e, count));
    final h = rules.explainHint()!;
    expect(h.kind, HintKind.conflict);
    expect(h.args['edge'], e);
    expect(h.value, count);
    final (a, b) = puzzle.map.edges[e];
    expect(
      h.args['over'],
      puzzle.map.need(rules.bridges, a) < 0 ||
          puzzle.map.need(rules.bridges, b) < 0,
    );
    expect(hintWords(_l10n, h).body, contains('more than the solution has'));
    expect(rules.fillHint(h), MoveResult.ignored);
    expect(rules.bridges[e], count);
  });

  test('bridges: the fallback claims no reason', () {
    // Two solutions, so logic has no step: only the answer is given.
    final map = bridgesMapOf('3.3...3.3');
    final h = explainBridges(map, [1, 1, 1, 1], [2, 1, 1, 2])!;
    expect(h.technique, 'bridges.beyond');
    expect(hintWords(_l10n, h).body, isNot(contains('must')));
  });
}

/// Checks by brute force that the cited cells alone force the value of [h]. The
/// mine count is used only where the text cites it, and no flag is.
void _checkMines(HintExplanation h, MinesRules rules) {
  final view = rules.view;
  final puzzle = rules.puzzle;
  expect(view[h.cell], minesHidden);
  expect(rules.isFlagged(h.cell), isFalse);
  if (h.technique == 'mines.beyond') {
    expect(puzzle.mines[h.cell], h.value);
    return;
  }
  for (final c in h.evidence) {
    // An open number, an opened mine, or a flag that a hint placed.
    expect(view[c] != minesHidden || rules.isHinted(c), isTrue);
  }
  final shown = {
    for (final c in h.evidence)
      if (view[c] >= 0) c: view[c],
  };
  int layouts(bool mine) => bruteMines(
    shown,
    puzzle.width,
    view.length,
    h.technique == 'mines.total' ? puzzle.mineCount : null,
    fixed: {
      // Open cells are seen to be safe, whatever their number says.
      for (var c = 0; c < view.length; c++)
        if (view[c] >= 0 && !shown.containsKey(c)) c: false,
      for (final c in h.evidence)
        if (view[c] < 0) c: true,
      h.cell: mine,
    },
    limit: 1,
  );
  expect(layouts(h.value == 1), 1);
  expect(layouts(h.value != 1), 0, reason: '${h.technique} does not force');
  if (h.technique == 'mines.single') {
    expect(shown.keys, [h.args['at']]);
  }
}

void _minesTests() {
  for (final difficulty in Difficulty.values) {
    test('mines ${difficulty.name}: explained steps solve it, each true', () {
      final techniques = <String, int>{};
      for (var seed = 0; seed < 20; seed++) {
        final random = Random(seed);
        final puzzle = const MinesV1().generate('explain|$seed', difficulty);
        final rules = minesKind.rules(puzzle);
        while (!rules.solved) {
          // Some correct flags of the player's own, which prove nothing.
          final cell = random.nextInt(puzzle.mines.length);
          if (puzzle.mines[cell] == 1 && !rules.isFlagged(cell)) {
            rules.apply(GridMove.note(cell, 1));
          }
          final before = List.of(rules.view);
          final h = rules.explainHint()!;
          expect(rules.view, before, reason: 'explaining changes nothing');
          expect(h.kind, HintKind.place);
          techniques[h.technique] = (techniques[h.technique] ?? 0) + 1;
          _checkMines(h, rules);
          _checkWords(h);
          expect(rules.fillHint(h), MoveResult.applied);
          expect(rules.fillHint(h), MoveResult.ignored);
          expect(rules.isHinted(h.cell), isTrue);
        }
      }
      // ignore: avoid_print
      print('mines ${difficulty.name}: $techniques');
      expect(techniques, contains('mines.single'));
      expect(techniques, contains('mines.chain'));
      if (difficulty == Difficulty.hard) {
        expect(techniques, contains('mines.pair'));
        expect(techniques, contains('mines.total'));
      }
    });
  }

  test('mines: a wrong flag is a conflict, never proof, and stays', () {
    final puzzle = const MinesV1().generate('probe|0', Difficulty.easy);
    final view = puzzle.opening();
    List<int> around(int c) => neighbours(c, puzzle.width, view.length);
    const cell = 4 * 8 + 5;
    // A number with a covered safe neighbour, here [cell].
    final n = around(cell).firstWhere((c) => view[c] > 0);
    final mines = around(n).where((c) => puzzle.mines[c] == 1).toList();
    expect(mines.length, view[n]);
    // Alone, no number is over its count. With the mines flagged too, one is.
    for (final others in [<int>[], mines]) {
      final rules = minesKind.rules(puzzle);
      for (final c in [...others, cell]) {
        rules.apply(GridMove.note(c, 1));
      }
      final h = rules.explainHint()!;
      expect(h.kind, HintKind.conflict);
      expect(h.cell, cell);
      expect(puzzle.mines[cell], 0);
      var reason = '';
      if (others.isEmpty) {
        expect(h.evidence, isEmpty);
      } else {
        final at = h.evidence.first;
        final marked = around(at).where(rules.isFlagged).toSet();
        expect(around(cell), contains(at));
        expect(marked.length, greaterThan(view[at]));
        expect(h.evidence.skip(1).toSet(), marked.difference({cell}));
        reason =
            'The highlighted ${view[at]} next to it has too many flags and '
            'mines around it. ';
      }
      expect(
        hintWords(_l10n, h).body,
        'There is no mine under the flag in row 5, column 6. '
        '${reason}Remove the flag before you go on.',
      );
      expect(rules.fillHint(h), MoveResult.ignored);
      expect(rules.isFlagged(cell), isTrue);
    }
  });

  test('mines: counting the mines left holds with an opened mine or none', () {
    final puzzle = const MinesV1().generate('explain|1', Difficulty.hard);
    for (final open in [false, true]) {
      final rules = minesKind.rules(puzzle);
      if (open) {
        rules.apply(GridMove.enter(puzzle.mines.indexOf(1), 1));
      }
      // The player makes every move, so no mine is hinted.
      var h = rules.explainHint()!;
      while (h.technique != 'mines.total') {
        rules.apply(
          h.value == 1 ? GridMove.note(h.cell, 1) : GridMove.enter(h.cell, 1),
        );
        h = rules.explainHint()!;
      }
      _checkMines(h, rules);
      expect(
        h.evidence.where((c) => rules.view[c] == minesMine).length,
        open ? 1 : 0,
      );
      expect(
        hintWords(_l10n, h).body,
        contains('so that the board has 20 mines in all, '),
      );
    }
  });

  test('mines: the fallback claims no reason', () {
    final puzzle = const MinesV1().generate('stuck', Difficulty.easy);
    // Nothing open, so logic has nothing to go on.
    final hidden = List.filled(puzzle.mines.length, minesHidden);
    final h = explainMines(puzzle, hidden, {}, {})!;
    expect(h.technique, 'mines.beyond');
    expect(puzzle.mines[h.cell], 0);
    expect(hintWords(_l10n, h).body, contains('does not explain'));
  });
}
