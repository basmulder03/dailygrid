import 'package:flutter/material.dart';

/// The colour of one kind of puzzle, on its home tile and around its board.
/// Every `PuzzleView` names its own.
enum PuzzleAccent {
  sudoku(Color(0xFFFFD466), Color(0xFFFFD166)),
  takuzu(Color(0xFFA8DDB5), Color(0xFF7EE0B0)),
  crowns(Color(0xFFFFB3A1), Color(0xFFFF8FA3)),
  mines(Color(0xFFC9C2FF), Color(0xFFC3B1FF)),
  bridges(Color(0xFFA5D8F3), Color(0xFF8FD3FF)),
  lightsOut(Color(0xFFFFC6DD), Color(0xFFFFB784));

  const PuzzleAccent(this.light, this.dark);

  final Color light;
  final Color dark;

  Color of(Brightness brightness) =>
      brightness == Brightness.light ? light : dark;
}

/// The ink of icons on an accent: dark in both themes, as every accent is pale.
Color accentInk(Brightness brightness) => brightness == Brightness.light
    ? const Color(0xFF2B2118)
    : const Color(0xFF2A2140);

/// A rounded card behind a board, edged in the puzzle's accent. It is painted
/// outside its own bounds, into the page padding, so the board keeps its size.
class BoardCard extends StatelessWidget {
  const BoardCard({super.key, required this.accent, required this.child});

  final PuzzleAccent accent;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.passthrough,
      children: [
        Positioned(
          left: -8,
          top: -8,
          right: -8,
          bottom: -8,
          child: DecoratedBox(
            key: const ValueKey('board-card'),
            decoration: BoxDecoration(
              color: colors.surfaceContainerLow,
              border: Border.all(color: accent.of(colors.brightness), width: 3),
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
        // So that ink splashes show above the card.
        Material(type: MaterialType.transparency, child: child),
      ],
    );
  }
}
