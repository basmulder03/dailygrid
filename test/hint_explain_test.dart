import 'dart:math';

import 'package:dailygrid/core/crowns.dart';
import 'package:dailygrid/core/crowns_kind.dart';
import 'package:dailygrid/core/grid.dart';
import 'package:dailygrid/core/grid_rules.dart';
import 'package:dailygrid/core/hint.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/sudoku.dart';
import 'package:dailygrid/core/sudoku_kind.dart';
import 'package:dailygrid/core/takuzu.dart';
import 'package:dailygrid/core/takuzu_kind.dart';
import 'package:flutter_test/flutter_test.dart';

typedef Make = GridRules Function(String seed, Difficulty difficulty);

final _kinds = <String, (Make, int)>{
  'sudoku': (
    (seed, d) => sudokuKind.rules(const SudokuV1().generate(seed, d)),
    12,
  ),
  'takuzu': (
    (seed, d) => takuzuKind.rules(const TakuzuV1().generate(seed, d)),
    25,
  ),
  'crowns': (
    (seed, d) => crownsKind.rules(const CrownsV1().generate(seed, d)),
    12,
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
  expect(h.evidence, isNot(contains(target)));
  for (final c in h.evidence) {
    expect(cells[c], isNot(0), reason: 'evidence cell $c is empty');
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
    case 'sudoku.advanced':
    case 'crowns.advanced':
      break;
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

void main() {
  for (final MapEntry(key: name, value: (make, seeds)) in _kinds.entries) {
    for (final difficulty in Difficulty.values) {
      test(
        '$name ${difficulty.name}: explained steps solve it, each true',
        () {
          final techniques = <String>{};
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
              final solver = rules.nextHint(before)!;
              expect(h.cell, solver.cell);
              expect(h.value, solver.value);
              expect(h.technique, isNot('logic'), reason: 'unexplained');
              techniques.add(h.technique);
              _checkPremises(
                h,
                before,
                rules.solution,
                rules is CrownsRules ? rules.regions : null,
              );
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
          print('$name ${difficulty.name}: ${techniques.toList()..sort()}');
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
