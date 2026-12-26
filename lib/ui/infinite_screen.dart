import 'dart:math';

import 'package:flutter/material.dart';

import '../data/app_model.dart';
import '../data/infinite_loader.dart';
import '../l10n/gen/app_localizations.dart';
import 'accents.dart';
import 'infinite_game_screen.dart';
import 'puzzle_names.dart';
import 'puzzle_view.dart';
import 'svg_icon.dart';

/// The puzzle types that have infinite puzzles, with the kept unfinished ones
/// marked. Nothing here counts for the days, the streak or the scoreboard.
class InfiniteScreen extends StatefulWidget {
  const InfiniteScreen({
    super.key,
    required this.model,
    required this.puzzles,
    required this.loader,
  });

  final AppModel model;
  final List<PuzzleView<Object?, Object?>> puzzles;
  final InfiniteLoader loader;

  @override
  State<InfiniteScreen> createState() => _InfiniteScreenState();
}

class _InfiniteScreenState extends State<InfiniteScreen> {
  static final _random = Random();

  List<PuzzleView<Object?, Object?>> get _available => [
    for (final view in widget.puzzles)
      if (!view.kind.unscheduled && !view.kind.withheldOn(widget.model.today))
        view,
  ];

  /// Back from a game, the markers and the count may have changed.
  Future<void> _open(
    PuzzleView<Object?, Object?> view, {
    bool surprise = false,
  }) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => InfiniteGameScreen(
          model: widget.model,
          view: view,
          loader: widget.loader,
          surprise: surprise,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final available = _available;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.infiniteTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.infiniteSolved(widget.loader.store.solved),
                  key: const ValueKey('infinite-solved'),
                  style: text.titleMedium,
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  key: const ValueKey('infinite-surprise'),
                  icon: const Icon(Icons.shuffle),
                  label: Text(l10n.infiniteSurprise),
                  onPressed: available.isEmpty
                      ? null
                      : () => _open(
                          available[_random.nextInt(available.length)],
                          surprise: true,
                        ),
                ),
                const SizedBox(height: 12),
                for (final view in available)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _InfiniteTile(
                      view: view,
                      unfinished: widget.loader.store.resume(view.kind) != null,
                      onTap: () => _open(view),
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

/// A puzzle type on the infinite screen, with its home tile's accent and icon.
class _InfiniteTile extends StatelessWidget {
  const _InfiniteTile({
    required this.view,
    required this.unfinished,
    required this.onTap,
  });

  final PuzzleView<Object?, Object?> view;
  final bool unfinished;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final id = view.kind.id;
    final brightness = Theme.of(context).brightness;
    final l10n = AppLocalizations.of(context);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Container(
        key: ValueKey('infinite-accent-$id'),
        decoration: BoxDecoration(
          border: BorderDirectional(
            start: BorderSide(color: view.accent.of(brightness), width: 8),
          ),
        ),
        child: ListTile(
          key: ValueKey('infinite-$id'),
          leading: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: view.accent.of(brightness),
              borderRadius: BorderRadius.circular(10),
            ),
            child: IconTheme.merge(
              data: IconThemeData(color: accentInk(brightness)),
              child: SvgIcon(view.icon),
            ),
          ),
          title: Text(puzzleName(l10n, view.kind)),
          subtitle: unfinished
              ? Icon(
                  Icons.pending_outlined,
                  key: ValueKey('infinite-marker-$id'),
                  size: 14,
                  semanticLabel: l10n.infiniteUnfinished,
                )
              : null,
          trailing: Text(unfinished ? l10n.tileContinue : l10n.tilePlay),
          onTap: onTap,
        ),
      ),
    );
  }
}
