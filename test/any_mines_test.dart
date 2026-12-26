import 'dart:math';

import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/mines.dart';
import 'package:dailygrid/core/mines_kind.dart';
import 'package:dailygrid/core/mines_solver.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:flutter_test/flutter_test.dart';

import '../site/dart/any/any.dart';
import 'brute_mines.dart';

Map<String, Object> _input(int width, int mines, List<int> view) => {
  'width': width,
  'height': view.length ~/ width,
  'mines': mines,
  'view': view,
};

void main() {
  test('every past daily is solved by opening what is forced', () {
    for (var day = 1; day <= 24; day++) {
      for (final difficulty in Difficulty.values) {
        final date = CalendarDate(2026, 12, day);
        final MinesPuzzle p = Daily(minesKind, date, difficulty).puzzle;
        final view = p.opening();
        while (true) {
          final answer = solve('mines', _input(p.width, p.mineCount, view));
          final forced = answer['solution']! as Map<String, Object>;
          final safe = forced['safe']! as List<int>;
          final mined = forced['mines']! as List<int>;
          expect(safe.every((c) => p.mines[c] == 0), isTrue);
          expect(mined.every((c) => p.mines[c] == 1), isTrue);
          expect(forced['guess'], isFalse, reason: '$date $difficulty');
          if (answer['status'] == 'unique') {
            expect(safe.length + mined.length, view.where((v) => v < 0).length);
            break;
          }
          expect(safe, isNotEmpty);
          for (final cell in safe) {
            openMines(view, p.mines, p.width, cell);
          }
        }
      }
    }
  });

  test('forced cells are those of brute force on small random boards', () {
    final random = Random(15);
    final seen = <Object?>{};
    for (var round = 0; round < 600; round++) {
      const width = 4;
      const cells = 16;
      // Numbers from a random layout, sometimes with a wrong count of mines.
      final layout = List.generate(cells, (_) => random.nextInt(4) ~/ 3);
      final view = List.filled(cells, minesHidden);
      final shown = <int, int>{};
      for (var cell = 0; cell < cells; cell++) {
        if (layout[cell] == 1 || random.nextInt(2) == 0) continue;
        view[cell] = shown[cell] = neighbours(
          cell,
          width,
          cells,
        ).where((n) => layout[n] == 1).length;
      }
      var total = layout.where((v) => v == 1).length;
      if (round % 3 == 0) total = random.nextInt(8);
      int count(Map<int, bool> fixed) =>
          bruteMines(shown, width, cells, total, fixed: fixed, limit: 1);

      final answer = solve('mines', _input(width, total, view));
      // A number with too few hidden cells around it is a broken rule.
      if (answer['status'] == 'invalid' || count({}) == 0) {
        expect(count({}), 0);
        expect(answer['status'], anyOf('none', 'invalid'));
        seen.add('none');
        continue;
      }
      final hidden = [
        for (var i = 0; i < cells; i++)
          if (!shown.containsKey(i)) i,
      ];
      final safe = [
        for (final c in hidden)
          if (count({c: true}) == 0) c,
      ];
      final mined = [
        for (final c in hidden)
          if (count({c: false}) == 0) c,
      ];
      final open = safe.length + mined.length < hidden.length;
      expect(answer['status'], open ? 'multiple' : 'unique');
      expect(answer['solution'], {
        'safe': safe,
        'mines': mined,
        'guess': open && safe.isEmpty,
      }, reason: '$total $view');
      seen.add(answer['status']);
    }
    expect(seen, {'none', 'unique', 'multiple'});
  });

  test('invalid input, a small budget and worst cases', () {
    for (final input in [
      _input(17, 1, List.filled(17, -1)),
      _input(4, 17, List.filled(16, -1)),
      _input(4, 1, List.filled(16, -2)),
      _input(4, 1, List.filled(16, 0)..[0] = 1),
    ]) {
      expect(solve('mines', input)['status'], 'invalid', reason: '$input');
    }
    final watch = Stopwatch()..start();
    final empty = _input(16, 40, List.filled(256, -1));
    expect(solve('mines', empty)['status'], 'multiple');
    // Every other row numbers: as many unknown neighbours as can be.
    final random = Random(15);
    final layout = [
      for (var i = 0; i < 256; i++)
        (i ~/ 16).isEven && random.nextInt(3) == 0 ? 1 : 0,
    ];
    final busy = _input(16, layout.where((v) => v == 1).length, [
      for (var i = 0; i < 256; i++)
        (i ~/ 16).isOdd
            ? neighbours(i, 16, 256).where((n) => layout[n] == 1).length
            : -1,
    ]);
    final status = solve('mines', busy)['status'];
    expect(status, anyOf('unique', 'multiple', 'gaveUp'));
    expect(solve('mines', busy, budget: 1)['status'], 'gaveUp');
    expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
  });

  test('conflicts are the flags and numbers that break a rule', () {
    final input = _input(3, 1, [1, -1, -1, -1, -1, -1, -1, -1, -1]);
    List<int> flags(List<int> cells) => [
      for (var i = 0; i < 9; i++) cells.contains(i) ? 1 : 0,
    ];
    expect(conflicts('mines', input, flags([1])), isEmpty);
    expect(conflicts('mines', input, flags([1, 3])), [0, 1, 3]);
    expect(conflicts('mines', input, flags([7, 8])), [7, 8]);
  });
}
