import 'package:flutter/material.dart';

/// Blocks all input to [child]: touch, keyboard focus and the actions of
/// assistive technology. The one place that makes a board read-only, whatever
/// the puzzle.
class ReadOnlyBoard extends StatelessWidget {
  const ReadOnlyBoard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Finished board, read only',
    child: ExcludeFocus(child: IgnorePointer(child: child)),
  );
}
