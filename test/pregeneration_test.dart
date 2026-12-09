import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/crowns_kind.dart';
import 'package:dailygrid/core/lights_out_kind.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/registry.dart';
import 'package:dailygrid/core/sudoku_kind.dart';
import 'package:dailygrid/core/takuzu_kind.dart';
import 'package:dailygrid/data/pregeneration.dart';
import 'package:flutter_test/flutter_test.dart';

const kinds = <PuzzleKind<Object?, Object?>>[
  lightsOutKind,
  sudokuKind,
  takuzuKind,
  crownsKind,
];

final today = crownsReleaseDate.addDays(5);

List<String> names(List<PregenJob> jobs) => [
  for (final (kind, date, difficulty) in jobs)
    '${kind.id} ${date.daysSince(today)} ${difficulty.name}',
];

List<PregenJob> order({
  CalendarDate? selected,
  Set<String> ready = const {},
  (PuzzleKind<Object?, Object?>, Difficulty)? lastOpened,
}) => pregenerationOrder(
  today: today,
  selected: selected ?? today,
  kinds: kinds,
  isReady: (kind, date, difficulty) =>
      ready.contains('${kind.id} ${date.daysSince(today)} ${difficulty.name}'),
  lastOpened: lastOpened,
);

void main() {
  test('today, then tomorrow, skipping kinds that are made at once', () {
    expect(names(order()), [
      for (final day in [0, 1])
        for (final kind in ['sudoku', 'takuzu', 'crowns'])
          for (final d in ['easy', 'medium', 'hard']) '$kind $day $d',
    ]);
  });

  test('ready puzzles are left out', () {
    expect(
      names(order(ready: {'sudoku 0 easy', 'takuzu 1 hard'})),
      isNot(anyOf(contains('sudoku 0 easy'), contains('takuzu 1 hard'))),
    );
    expect(names(order(ready: {'sudoku 0 easy'})).length, 17);
  });

  test('the puzzle opened last comes first, then its kind', () {
    final jobs = names(order(lastOpened: (takuzuKind, Difficulty.medium)));
    expect(jobs.take(3), ['takuzu 0 medium', 'takuzu 0 easy', 'takuzu 0 hard']);
    expect(jobs[3], 'sudoku 0 easy');
    expect(jobs.skip(9).first, 'sudoku 1 easy');
  });

  test('the last opened one is skipped if ready, its kind still first', () {
    final jobs = names(
      order(
        ready: {'takuzu 0 medium'},
        lastOpened: (takuzuKind, Difficulty.medium),
      ),
    );
    expect(jobs.take(2), ['takuzu 0 easy', 'takuzu 0 hard']);
  });

  test('a selected past day comes last', () {
    final jobs = names(order(selected: today.addDays(-3)));
    expect(jobs.length, 27);
    expect(jobs.skip(18).first, 'sudoku -3 easy');
  });

  test('a selected today adds nothing', () {
    expect(order(selected: today).length, 18);
  });

  test('nothing before the launch date', () {
    final jobs = pregenerationOrder(
      today: launchDate.addDays(-5),
      selected: launchDate.addDays(-5),
      kinds: kinds,
      isReady: (_, _, _) => false,
    );
    expect(jobs, isEmpty);
  });

  test('the day before launch still makes launch day', () {
    final jobs = pregenerationOrder(
      today: launchDate.addDays(-1),
      selected: launchDate.addDays(-1),
      kinds: kinds,
      isReady: (_, _, _) => false,
    );
    // Crowns does not exist yet on launch day.
    expect(jobs.length, 6);
    expect(jobs.map((j) => j.$1.id), isNot(contains('crowns')));
  });

  test('crowns are never made for a day before their release', () {
    final eve = crownsReleaseDate.addDays(-1);
    final jobs = pregenerationOrder(
      today: eve,
      selected: crownsReleaseDate.addDays(-4),
      kinds: kinds,
      isReady: (_, _, _) => false,
    );
    expect(
      [
        for (final (kind, date, _) in jobs)
          if (kind.id == 'crowns') date,
      ],
      [crownsReleaseDate, crownsReleaseDate, crownsReleaseDate],
      reason: 'only the release day, as tomorrow',
    );
    // The day itself and a past day after it are both made.
    final after = pregenerationOrder(
      today: crownsReleaseDate,
      selected: crownsReleaseDate,
      kinds: kinds,
      isReady: (_, _, _) => false,
    );
    expect(
      after.where((j) => j.$1.id == 'crowns' && j.$2 == crownsReleaseDate),
      hasLength(3),
    );
  });
}
