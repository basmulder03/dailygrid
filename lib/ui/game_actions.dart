import 'package:flutter/widgets.dart';

/// Undo, restart and settings of the game, offered to a board that puts them on its own
/// action row next to its other actions.
class GameActions extends InheritedWidget {
  const GameActions({
    super.key,
    required this.canUndo,
    required this.onUndo,
    required this.onRestart,
    this.onSettings,
    required super.child,
  });

  final bool canUndo;
  final VoidCallback onUndo;
  final VoidCallback onRestart;

  /// Opens the puzzle settings; null shows no button.
  final VoidCallback? onSettings;

  static GameActions? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GameActions>();

  @override
  bool updateShouldNotify(GameActions old) =>
      canUndo != old.canUndo ||
      (onSettings == null) != (old.onSettings == null);
}
