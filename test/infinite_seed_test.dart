import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/sudoku_kind.dart';
import 'package:dailygrid/data/infinite_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('seeds are unique, well formed and never daily seeds', () async {
    SharedPreferences.setMockInitialValues({});
    final store = InfiniteStore(await SharedPreferences.getInstance());
    final format = RegExp(
      r'^dg1inf\|sudoku\|v1\|[0-9a-f]{32}\|(easy|medium|hard)$',
    );
    final seeds = <String>{};
    for (var i = 0; i < 20; i++) {
      // Before launch too, where the first version applies.
      final slot = store.create(sudokuKind, const CalendarDate(2026, 1, 1));
      expect(slot.seed, matches(format));
      expect(slot.seed, endsWith('|${slot.difficulty.name}'));
      expect(slot.seed.startsWith('dg1|'), isFalse);
      seeds.add(slot.seed);
    }
    expect(seeds, hasLength(20));
    // The kept record makes the same puzzle again.
    expect(store.resume(sudokuKind)!.seed, seeds.last);
  });
}
