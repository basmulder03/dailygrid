import 'package:dailygrid/core/bridges_kind.dart';
import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/crowns_kind.dart';
import 'package:dailygrid/core/lights_out.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('launch date and published versions', () {
    expect(launchDate, const CalendarDate(2026, 12, 1));
    expect(lightsOutRegistry.first.effectiveFrom, launchDate);
    expect(lightsOutRegistry.first.version, 1);
    expect(lightsOutRegistry.first.engine, isA<LightsOutV1>());
  });

  test('entries are in order with increasing versions', () {
    for (var i = 1; i < lightsOutRegistry.length; i++) {
      final previous = lightsOutRegistry[i - 1];
      final entry = lightsOutRegistry[i];
      expect(entry.effectiveFrom.isAfter(previous.effectiveFrom), isTrue);
      expect(entry.version, greaterThan(previous.version));
    }
  });

  test('a new version applies only from its date', () {
    const later = CalendarDate(2027, 2, 1);
    const registry = [
      GeneratorEntry(launchDate, 1, LightsOutV1()),
      GeneratorEntry(later, 2, LightsOutV1()),
    ];
    expect(entryFor(launchDate, registry).version, 1);
    expect(entryFor(later.addDays(-1), registry).version, 1);
    expect(entryFor(later, registry).version, 2);
    expect(entryFor(later.addDays(30), registry).version, 2);
    expect(
      () => entryFor(launchDate.addDays(-1), registry),
      throwsArgumentError,
    );
  });

  test('crowns and bridges are offered from launch day', () {
    for (final PuzzleKind<Object?, Object?> kind in [crownsKind, bridgesKind]) {
      expect(kind.firstDate, launchDate);
      expect(kind.withheldOn(launchDate), isFalse);
      expect(Daily(kind, launchDate, Difficulty.easy), isNotNull);
    }
  });

  test('seed string', () {
    expect(
      DailyPuzzle(launchDate, Difficulty.easy).seed,
      'dg1|lightsout|v1|2026-12-01|easy',
    );
  });
}
