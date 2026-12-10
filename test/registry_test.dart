import 'package:dailygrid/core/bridges.dart';
import 'package:dailygrid/core/bridges_kind.dart';
import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/crowns.dart';
import 'package:dailygrid/core/crowns_kind.dart';
import 'package:dailygrid/core/lights_out.dart';
import 'package:dailygrid/core/lights_out_kind.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/core/sudoku_kind.dart';
import 'package:dailygrid/core/takuzu_kind.dart';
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

  test('crowns start on their release date and are never made before it', () {
    expect(crownsReleaseDate, const CalendarDate(2026, 12, 10));
    expect(crownsReleaseDate.isAfter(launchDate), isTrue);
    expect(crownsRegistry, hasLength(1));
    expect(crownsRegistry.first.effectiveFrom, crownsReleaseDate);
    expect(crownsRegistry.first.version, 1);
    expect(crownsRegistry.first.engine, isA<CrownsV1>());
    expect(entryFor(crownsReleaseDate, crownsRegistry).version, 1);
    expect(entryFor(crownsReleaseDate.addDays(900), crownsRegistry).version, 1);
    for (final day in [launchDate, crownsReleaseDate.addDays(-1)]) {
      expect(() => entryFor(day, crownsRegistry), throwsArgumentError);
      expect(
        () => Daily(crownsKind, day, Difficulty.easy),
        throwsArgumentError,
      );
    }
    expect(Daily(crownsKind, crownsReleaseDate, Difficulty.easy), isNotNull);
  });

  test('only a kind that starts after launch is withheld on launched days', () {
    final day = crownsReleaseDate.addDays(-1);
    expect(crownsKind.firstDate, crownsReleaseDate);
    expect(crownsKind.withheldOn(launchDate), isTrue);
    expect(crownsKind.withheldOn(day), isTrue);
    expect(crownsKind.withheldOn(crownsReleaseDate), isFalse);
    expect(crownsKind.withheldOn(launchDate.addDays(-1)), isFalse);
    for (final PuzzleKind<Object?, Object?> kind in [
      lightsOutKind,
      sudokuKind,
      takuzuKind,
    ]) {
      expect(kind.firstDate, launchDate);
      expect(kind.withheldOn(launchDate), isFalse);
      expect(kind.withheldOn(day), isFalse);
    }
  });

  test('bridges start on their release date and are never made before it', () {
    expect(bridgesReleaseDate, const CalendarDate(2026, 12, 12));
    expect(bridgesRegistry, hasLength(1));
    expect(bridgesRegistry.first.effectiveFrom, bridgesReleaseDate);
    expect(bridgesRegistry.first.version, 1);
    expect(bridgesRegistry.first.engine, isA<BridgesV1>());
    expect(bridgesKind.firstDate, bridgesReleaseDate);
    for (final day in [launchDate, bridgesReleaseDate.addDays(-1)]) {
      expect(bridgesKind.withheldOn(day), isTrue);
      expect(
        () => Daily(bridgesKind, day, Difficulty.easy),
        throwsArgumentError,
      );
    }
    expect(bridgesKind.withheldOn(bridgesReleaseDate), isFalse);
  });

  test('seed string', () {
    expect(
      DailyPuzzle(launchDate, Difficulty.easy).seed,
      'dg1|lightsout|v1|2026-12-01|easy',
    );
  });
}
