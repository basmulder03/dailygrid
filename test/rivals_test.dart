import 'package:dailygrid/core/crowns_kind.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('rivals are deterministic and never beat the optimum', () {
    var withMistakes = 0;
    var fastTotal = 0;
    var slowTotal = 0;
    for (var day = 0; day < 200; day++) {
      for (final difficulty in Difficulty.values) {
        final daily = DailyPuzzle(launchDate.addDays(day), difficulty);
        final rivals = daily.rivals();
        expect(rivals, hasLength(5));
        final again = daily.rivals();
        for (var i = 0; i < rivals.length; i++) {
          final extra = rivals[i].moves - daily.puzzle.optimum;
          expect(extra, greaterThanOrEqualTo(0));
          expect(extra.isEven, isTrue, reason: 'a mistake adds 2 moves');
          if (extra > 0) withMistakes++;
          expect(rivals[i].timeMs, greaterThan(0));
          expect(again[i].moves, rivals[i].moves);
          expect(again[i].timeMs, rivals[i].timeMs);
        }
        fastTotal += rivals.first.timeMs;
        slowTotal += rivals.last.timeMs;
      }
    }
    expect(withMistakes, greaterThan(0));
    expect(fastTotal, lessThan(slowTotal));
  });

  test('crowns rivals are deterministic and ranked by time with penalties', () {
    for (var day = 0; day < 10; day++) {
      for (final difficulty in Difficulty.values) {
        final daily = Daily(
          crownsKind,
          crownsReleaseDate.addDays(day),
          difficulty,
        );
        final rivals = daily.rivals();
        expect(rivals, hasLength(crownsKind.rivalCount));
        expect(crownsKind.ranking, Ranking.timeWithPenalties);
        for (final r in rivals) {
          expect(r.timeMs, greaterThan(0));
          // At least one move per crown.
          expect(r.moves, greaterThanOrEqualTo(daily.puzzle.size));
        }
        final again = daily.rivals();
        for (var i = 0; i < rivals.length; i++) {
          expect(again[i].timeMs, rivals[i].timeMs);
          expect(again[i].name, rivals[i].name);
        }
      }
    }
  });
}
