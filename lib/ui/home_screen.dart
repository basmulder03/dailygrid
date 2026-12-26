import 'package:flutter/material.dart';

import '../core/registry.dart';
import '../data/app_model.dart';
import '../data/infinite_loader.dart';
import '../l10n/gen/app_localizations.dart';
import 'accents.dart';
import 'date_strip.dart';
import 'difficulty_sheet.dart';
import 'format.dart';
import 'infinite_screen.dart';
import 'puzzle_names.dart';
import 'puzzle_view.dart';
import 'settings_screen.dart';
import 'svg_icon.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.model,
    required this.puzzles,
    required this.infinite,
  });

  final AppModel model;
  final List<PuzzleView<Object?, Object?>> puzzles;
  final InfiniteLoader infinite;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(AppLocalizations.of(context).appTitle),
      actions: [
        IconButton(
          tooltip: AppLocalizations.of(context).settings,
          icon: const Icon(Icons.settings),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => SettingsScreen(model: model, puzzles: puzzles),
            ),
          ),
        ),
      ],
    ),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: model,
        builder: (context, _) {
          final wide = MediaQuery.widthOf(context) >= 600;
          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: Column(
                children: [
                  if (model.launched) DateStrip(model: model, puzzles: puzzles),
                  Expanded(
                    child: SingleChildScrollView(
                      key: const ValueKey('home-list'),
                      padding: const EdgeInsets.all(16),
                      child: SizedBox(
                        width: double.infinity,
                        child: model.launched
                            ? _tiles(context, wide)
                            : Text(
                                AppLocalizations.of(context).firstPuzzlesArrive(
                                  longDate(
                                    AppLocalizations.of(context),
                                    launchDate,
                                  ),
                                ),
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );

  Widget _tiles(BuildContext context, bool wide) {
    const gap = 8.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          longDate(AppLocalizations.of(context), model.selected),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: gap),
        LayoutBuilder(
          builder: (context, box) {
            final width = wide ? (box.maxWidth - gap) / 2 : box.maxWidth;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final view in puzzles)
                  SizedBox(
                    width: width,
                    child: _PuzzleTile(model: model, view: view),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: gap),
        _InfiniteEntry(model: model, puzzles: puzzles, loader: infinite),
      ],
    );
  }
}

/// Opens the infinite puzzles, which are not part of any day.
class _InfiniteEntry extends StatelessWidget {
  const _InfiniteEntry({
    required this.model,
    required this.puzzles,
    required this.loader,
  });

  final AppModel model;
  final List<PuzzleView<Object?, Object?>> puzzles;
  final InfiniteLoader loader;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        key: const ValueKey('infinite-entry'),
        leading: const Icon(Icons.all_inclusive),
        title: Text(l10n.infiniteTitle),
        subtitle: Text(l10n.infiniteEntryHint),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                InfiniteScreen(model: model, puzzles: puzzles, loader: loader),
          ),
        ),
      ),
    );
  }
}

class _PuzzleTile extends StatelessWidget {
  const _PuzzleTile({required this.model, required this.view});

  final AppModel model;
  final PuzzleView<Object?, Object?> view;

  @override
  Widget build(BuildContext context) {
    final id = view.kind.id;
    final date = model.selected;
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    if (view.kind.withheldOn(date)) return _unreleased(context);
    final each = model.difficultyStatus(view.kind, date);
    final status = model.status(view.kind, date);
    final solved = each.where((s) => s == DayStatus.solved).length;
    final l10n = AppLocalizations.of(context);
    final name = puzzleName(l10n, view.kind);
    final action = status == DayStatus.inProgress
        ? l10n.tileContinue
        : status == DayStatus.solved
        ? l10n.tileDone
        : l10n.tilePlay;
    return Semantics(
      button: true,
      excludeSemantics: true,
      label: status == DayStatus.inProgress
          ? l10n.tileLabelInProgress(name, solved, each.length)
          : l10n.tileLabel(name, solved, each.length),
      onTap: () => showDifficultySheet(context, model: model, view: view),
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('tile-$id'),
          borderRadius: BorderRadius.circular(12),
          onTap: () => showDifficultySheet(context, model: model, view: view),
          child: _accented(
            context,
            Row(
              children: [
                _backed(context, SvgIcon(view.icon)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: text.titleMedium),
                      const SizedBox(height: 2),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          for (final s in each) _pip(s, colors),
                          if (status == DayStatus.inProgress)
                            Padding(
                              padding: const EdgeInsets.only(left: 4),
                              child: Icon(
                                Icons.pending_outlined,
                                key: ValueKey('tile-marker-$id'),
                                size: 14,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(action, style: text.labelLarge),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// A day before the puzzle exists: the tile stays, says why, and opens
  /// nothing.
  Widget _unreleased(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final id = view.kind.id;
    final l10n = AppLocalizations.of(context);
    final name = puzzleName(l10n, view.kind);
    final arrives = longDate(l10n, view.kind.firstDate);
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: l10n.tileLabelUnreleased(name, arrives),
      child: Card(
        key: ValueKey('tile-$id'),
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: _accented(
          context,
          Row(
            children: [
              _backed(context, const Icon(Icons.lock_outline)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: text.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      key: ValueKey('tile-reason-$id'),
                      l10n.arrivesOn(arrives),
                      style: text.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The tile's content, with the puzzle's accent as a strip at its start.
  Widget _accented(BuildContext context, Widget child) => Container(
    key: ValueKey('tile-accent-${view.kind.id}'),
    decoration: BoxDecoration(
      border: BorderDirectional(
        start: BorderSide(
          color: view.accent.of(Theme.of(context).brightness),
          width: 8,
        ),
      ),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
    child: child,
  );

  Widget _backed(BuildContext context, Widget icon) {
    final brightness = Theme.of(context).brightness;
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: view.accent.of(brightness),
        borderRadius: BorderRadius.circular(10),
      ),
      child: IconTheme.merge(
        data: IconThemeData(color: accentInk(brightness)),
        child: icon,
      ),
    );
  }

  /// Shape, not colour, tells the states apart: check, half ring, outline.
  Widget _pip(DayStatus status, ColorScheme colors) => Padding(
    padding: const EdgeInsets.only(right: 4),
    child: Icon(
      switch (status) {
        DayStatus.solved => Icons.check_circle,
        DayStatus.inProgress => Icons.timelapse,
        DayStatus.untouched => Icons.circle_outlined,
      },
      size: 16,
      color: colors.onSurface,
    ),
  );
}
