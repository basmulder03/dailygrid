import 'package:flutter/material.dart';

import '../core/hint.dart';
import '../l10n/gen/app_localizations.dart';

/// Undo, restart and settings of the game, offered to a board that puts them on its own
/// action row next to its other actions.
class GameActions extends InheritedWidget {
  const GameActions({
    super.key,
    required this.canUndo,
    required this.onUndo,
    required this.onRestart,
    this.onSettings,
    this.onSelect,
    this.openHint,
    this.onHint,
    this.onFillHint,
    this.onCloseHint,
    required super.child,
  });

  final bool canUndo;
  final VoidCallback onUndo;
  final VoidCallback onRestart;

  /// Opens the puzzle settings; null shows no button.
  final VoidCallback? onSettings;

  /// Told which cell the player has gone to.
  final ValueChanged<int>? onSelect;

  /// The explained hint on screen, if any.
  final HintExplanation? openHint;

  /// Shows an explained hint; null if the puzzle has none, and the board asks
  /// for the plain hint move instead.
  final VoidCallback? onHint;
  final VoidCallback? onFillHint;
  final VoidCallback? onCloseHint;

  static GameActions? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GameActions>();

  @override
  bool updateShouldNotify(GameActions old) =>
      canUndo != old.canUndo ||
      !identical(openHint, old.openHint) ||
      (onHint == null) != (old.onHint == null) ||
      (onSettings == null) != (old.onSettings == null) ||
      (onSelect == null) != (old.onSelect == null);
}

/// Every action of a board on one row, as icons with tooltips so that they fit
/// at any text size: the board's own [children], then undo, restart and the
/// puzzle settings from the [GameActions] around it.
class ActionRow extends StatelessWidget {
  const ActionRow({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final game = GameActions.maybeOf(context);
    final l10n = AppLocalizations.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        ...children,
        if (game != null) ...[
          IconButton.outlined(
            tooltip: l10n.undo,
            icon: const Icon(Icons.undo),
            onPressed: game.canUndo ? game.onUndo : null,
          ),
          IconButton.outlined(
            tooltip: l10n.restart,
            icon: const Icon(Icons.restart_alt),
            onPressed: game.onRestart,
          ),
          if (game.onSettings != null)
            IconButton.outlined(
              tooltip: l10n.puzzleSettings,
              icon: const Icon(Icons.tune),
              onPressed: game.onSettings,
            ),
        ],
      ],
    );
  }
}
