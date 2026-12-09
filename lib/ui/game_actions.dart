import 'package:flutter/widgets.dart';

/// Undo and restart of the game, offered to a board that puts them on its own
/// action row next to its other actions.
class GameActions extends InheritedWidget {
  const GameActions({
    super.key,
    required this.canUndo,
    required this.onUndo,
    required this.onRestart,
    required super.child,
  });

  final bool canUndo;
  final VoidCallback onUndo;
  final VoidCallback onRestart;

  static GameActions? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GameActions>();

  @override
  bool updateShouldNotify(GameActions old) => canUndo != old.canUndo;
}
