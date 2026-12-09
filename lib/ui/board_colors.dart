import 'package:flutter/material.dart';

/// How one grid cell is painted. Every colour is opaque, so the contrast of
/// text and outlines against the fill is the real one.
class CellLook {
  const CellLook({
    required this.background,
    required this.foreground,
    this.outline,
    this.outlineWidth = 0,
  });

  final Color background;
  final Color foreground;

  /// A ring inside the cell, so that a state never relies on tint alone.
  final Color? outline;
  final double outlineWidth;
}

/// The look of a cell with the given states. Earlier states win.
CellLook cellLook(
  ColorScheme colors, {
  bool selected = false,
  bool wrong = false,
  bool hinted = false,
  bool sameDigit = false,
  bool peer = false,
  bool conflict = false,
  bool greyed = false,
  bool given = false,
}) {
  if (selected) {
    return CellLook(
      background: colors.primaryContainer,
      // A mistake stays red under the selection.
      foreground: wrong ? colors.error : colors.onPrimaryContainer,
      outline: wrong ? colors.error : colors.primary,
      outlineWidth: 3,
    );
  }
  if (wrong || conflict) {
    return CellLook(
      background: colors.errorContainer,
      foreground: colors.onErrorContainer,
      outline: sameDigit ? colors.onErrorContainer : null,
      outlineWidth: sameDigit ? 2 : 0,
    );
  }
  if (hinted) {
    return CellLook(
      background: colors.tertiaryContainer,
      foreground: colors.onTertiaryContainer,
      outline: sameDigit ? colors.onTertiaryContainer : null,
      outlineWidth: sameDigit ? 2 : 0,
    );
  }
  if (sameDigit) {
    return CellLook(
      background: colors.secondaryContainer,
      foreground: colors.onSecondaryContainer,
      outline: colors.onSecondaryContainer,
      outlineWidth: 2,
    );
  }
  if (peer) {
    return CellLook(
      background: Color.alphaBlend(
        colors.primaryContainer.withValues(alpha: 0.6),
        colors.surface,
      ),
      foreground: given ? colors.onSurface : colors.primary,
    );
  }
  if (greyed) {
    return CellLook(
      background: Color.alphaBlend(
        colors.onSurface.withValues(alpha: 0.08),
        colors.surface,
      ),
      foreground: colors.onSurface,
    );
  }
  return CellLook(
    background: given ? colors.surfaceContainerHighest : colors.surface,
    foreground: given ? colors.onSurface : colors.primary,
  );
}

/// The thin line between cells, and the heavy one between boxes.
Color boardLine(ColorScheme colors, {required bool heavy}) =>
    heavy ? colors.onSurface : colors.outline;
