import 'dart:math';

import 'package:flutter/material.dart';

import '../core/calendar_date.dart';
import '../core/puzzle.dart';
import '../core/registry.dart';
import '../data/app_model.dart';
import '../l10n/gen/app_localizations.dart';
import 'board_colors.dart';
import 'format.dart';
import 'puzzle_view.dart';

enum _Done { none, partly, all }

/// One line of playable days, launch to today, opening at today.
class DateStrip extends StatelessWidget {
  const DateStrip({super.key, required this.model, required this.puzzles});

  final AppModel model;
  final List<PuzzleView<Object?, Object?>> puzzles;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    return SizedBox(
      height: 28 + scaler.scale(56),
      child: Row(
        children: [
          Expanded(
            // Reversed: offset zero is today, at the right-hand end.
            child: ListView.builder(
              key: const ValueKey('date-strip'),
              scrollDirection: Axis.horizontal,
              reverse: true,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              itemExtent: max(56, scaler.scale(44)),
              itemCount: model.today.daysSince(launchDate) + 1,
              itemBuilder: (context, index) =>
                  _day(context, model.today.addDays(-index)),
            ),
          ),
          _streak(context),
        ],
      ),
    );
  }

  Widget _streak(BuildContext context) {
    final theme = Theme.of(context);
    final streak = model.streak;
    final look = streakLook(theme.colorScheme);
    return Semantics(
      key: const ValueKey('streak'),
      label: 'Streak: $streak ${streak == 1 ? 'day' : 'days'}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(left: 4, right: 12),
        // Capped, so that the days keep their room on a narrow phone.
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 112),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Container(
              key: const ValueKey('streak-badge'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: ShapeDecoration(
                color: look.background,
                shape: StadiumBorder(
                  side: look.outline == null
                      ? BorderSide.none
                      : BorderSide(
                          color: look.outline!,
                          width: look.outlineWidth,
                        ),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.local_fire_department,
                    size: 28,
                    color: look.foreground,
                  ),
                  Text(
                    '$streak',
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: look.foreground,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  _Done _done(CalendarDate day) {
    final solved = [
      for (final view in puzzles)
        if (!view.kind.withheldOn(day))
          for (final difficulty in Difficulty.values)
            model.result(day, difficulty, kind: view.kind) != null,
    ];
    if (!solved.contains(true)) return _Done.none;
    return solved.contains(false) ? _Done.partly : _Done.all;
  }

  Widget _day(BuildContext context, CalendarDate day) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final selected = day == model.selected;
    final today = day == model.today;
    final done = _done(day);
    final unfinished = model.hasUnfinished(day, [
      for (final view in puzzles) view.kind,
    ]);
    final highlight = highlightLook(colors);
    final foreground = selected ? highlight.foreground : colors.onSurface;
    final small = theme.textTheme.labelSmall?.copyWith(color: foreground);
    final radius = BorderRadius.circular(12);
    return Semantics(
      button: true,
      selected: selected,
      label: [
        longDate(l10n, day),
        if (today) 'today',
        if (done == _Done.all) 'all solved',
        if (done == _Done.partly) 'partly solved',
        if (unfinished) 'unfinished game',
      ].join(', '),
      onTap: () => model.select(day),
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('day-$day'),
        borderRadius: radius,
        onTap: () => model.select(day),
        child: Container(
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            borderRadius: radius,
            color: selected ? highlight.background : null,
            border: selected && highlight.outline != null
                ? Border.all(
                    color: highlight.outline!,
                    width: highlight.outlineWidth,
                  )
                : today
                ? Border.all(color: colors.primary, width: 2)
                : Border.all(color: colors.outline),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              children: [
                Text(weekdayShort(l10n, day), style: small),
                Text(
                  dayOfMonth(l10n, day),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: foreground,
                  ),
                ),
                Text(monthShort(l10n, day), style: small),
                SizedBox(
                  height: 14,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      switch (done) {
                        _Done.none => const SizedBox.shrink(),
                        _Done.partly => Icon(
                          Icons.timelapse,
                          size: 14,
                          color: foreground,
                        ),
                        _Done.all => Icon(
                          Icons.check_circle,
                          size: 14,
                          color: foreground,
                        ),
                      },
                      // A small open diamond: a game is waiting here.
                      if (unfinished)
                        Icon(
                          Icons.diamond_outlined,
                          key: ValueKey('day-marker-$day'),
                          size: 10,
                          color: foreground,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
