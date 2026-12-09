import '../core/calendar_date.dart';
import '../core/puzzle.dart';
import '../core/registry.dart';

typedef PregenJob = (
  PuzzleKind<Object?, Object?> kind,
  CalendarDate date,
  Difficulty difficulty,
);

/// What to generate in the background, most wanted first: today's puzzles that
/// are not ready (the one opened last, then its kind, first), then tomorrow's,
/// then the [selected] day if it is a past one.
List<PregenJob> pregenerationOrder({
  required CalendarDate today,
  required CalendarDate selected,
  required List<PuzzleKind<Object?, Object?>> kinds,
  required bool Function(
    PuzzleKind<Object?, Object?> kind,
    CalendarDate date,
    Difficulty difficulty,
  )
  isReady,
  (PuzzleKind<Object?, Object?>, Difficulty)? lastOpened,
}) {
  List<PregenJob> missing(CalendarDate date) => [
    if (!date.isBefore(launchDate))
      for (final kind in kinds)
        if (kind.generatesInBackground && !kind.withheldOn(date))
          for (final difficulty in Difficulty.values)
            if (!isReady(kind, date, difficulty)) (kind, date, difficulty),
  ];

  int rank(PregenJob job) {
    if (lastOpened == null || job.$1.id != lastOpened.$1.id) return 2;
    return job.$3 == lastOpened.$2 ? 0 : 1;
  }

  final now = missing(today);
  return [
    for (final r in [0, 1, 2]) ...now.where((job) => rank(job) == r),
    ...missing(today.addDays(1)),
    if (selected.isBefore(today)) ...missing(selected),
  ];
}
