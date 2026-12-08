import 'package:flutter/material.dart';

import '../core/calendar_date.dart';
import '../core/puzzle.dart';
import '../core/registry.dart';
import '../data/app_model.dart';
import 'format.dart';
import 'puzzle_view.dart';

/// One month of playable days: nothing before launch or after today.
class PuzzleCalendar extends StatelessWidget {
  const PuzzleCalendar({super.key, required this.model, required this.puzzles});

  final AppModel model;
  final List<PuzzleView<Object?, Object?>> puzzles;

  @override
  Widget build(BuildContext context) {
    final selected = model.selected;
    final first = CalendarDate(selected.year, selected.month, 1);
    final next = CalendarDate.of(
      DateTime.utc(selected.year, selected.month + 1),
    );
    final previousEnd = first.addDays(-1);
    final days = [
      for (var day = first; day.isBefore(next); day = day.addDays(1)) day,
    ];
    return Column(
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Previous month',
              icon: const Icon(Icons.chevron_left),
              onPressed: previousEnd.isBefore(launchDate)
                  ? null
                  : () => model.select(previousEnd),
            ),
            Expanded(
              child: Text(
                '${monthNames[first.month - 1]} ${first.year}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            IconButton(
              tooltip: 'Next month',
              icon: const Icon(Icons.chevron_right),
              onPressed: next.isAfter(model.today)
                  ? null
                  : () => model.select(next),
            ),
          ],
        ),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (final name in weekdayNames)
              Center(child: Text(name.substring(0, 2))),
            for (var i = 1; i < first.weekday; i++) const SizedBox(),
            for (final day in days)
              if (day.isBefore(launchDate) || day.isAfter(model.today))
                const SizedBox()
              else
                _day(context, day),
          ],
        ),
      ],
    );
  }

  Widget _day(BuildContext context, CalendarDate day) {
    final colors = Theme.of(context).colorScheme;
    final selected = day == model.selected;
    final solved = puzzles.any(
      (view) => Difficulty.values.any(
        (d) => model.result(day, d, kind: view.kind) != null,
      ),
    );
    final foreground = selected ? colors.onPrimary : colors.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      label: '${longDate(day)}${solved ? ', solved' : ''}',
      onTap: () => model.select(day),
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('day-$day'),
        customBorder: const CircleBorder(),
        onTap: () => model.select(day),
        child: Container(
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: selected ? colors.primary : null,
            border: day == model.today
                ? Border.all(color: colors.primary, width: 2)
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('${day.day}', style: TextStyle(color: foreground)),
              if (solved) Icon(Icons.check, size: 12, color: foreground),
            ],
          ),
        ),
      ),
    );
  }
}
