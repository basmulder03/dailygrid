import 'package:flutter/widgets.dart';

import '../core/hint.dart';

/// Undo, restart and settings of the game, offered to a board that puts them on its own
/// action row next to its other actions.
class GameActions extends InheritedWidget {
  const GameActions({
    super.key,
    required this.canUndo,
    required this.onUndo,
    required this.onRestart,
    this.onSettings,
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
      (onSettings == null) != (old.onSettings == null);
}
