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
  bool hintFocus = false,
  bool hintEvidence = false,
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
  if (hintEvidence || hintFocus) {
    final brightness = colors.brightness;
    return CellLook(
      background: hintEvidence
          ? hintEvidenceFill(brightness)
          : hintFocusFill(brightness),
      foreground: hintInk(brightness),
      // Not by tint alone: the cells the reasoning uses get a heavier ring.
      outline: hintInk(brightness),
      outlineWidth: hintEvidence ? 3 : 1,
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

/// Fill of the cells an explained hint looks at (a row, column, box or
/// region), and of the cells whose contents it uses. Text and rings in
/// [hintInk] reach 4.5:1 against both, and the cells differ in ring weight as
/// well as tint.
Color hintFocusFill(Brightness brightness) => brightness == Brightness.light
    ? const Color(0xFFDCEBFF)
    : const Color(0xFF2C4670);

Color hintEvidenceFill(Brightness brightness) => brightness == Brightness.light
    ? const Color(0xFFA9CCFF)
    : const Color(0xFF3D64A0);

Color hintInk(Brightness brightness) => brightness == Brightness.light
    ? const Color(0xFF2B2118)
    : const Color(0xFFFFF4E8);

/// The highlight: gold with ink by day, peach by night. Gold hardly differs
/// from the cream page, so by day it also gets an ink [CellLook.outline].
CellLook highlightLook(ColorScheme colors) =>
    colors.brightness == Brightness.light
    ? CellLook(
        background: colors.primaryContainer,
        foreground: colors.onPrimaryContainer,
        outline: colors.onSurface,
        outlineWidth: 3,
      )
    : CellLook(background: colors.primary, foreground: colors.onPrimary);

/// The streak badge beside the date strip.
CellLook streakLook(ColorScheme colors) => highlightLook(colors);

/// The look of a Lights Out light. A lit one is the highlight; an unlit one is
/// at least 3:1 darker.
CellLook lightLook(ColorScheme colors, {required bool on}) {
  if (on) return highlightLook(colors);
  return colors.brightness == Brightness.light
      ? CellLook(
          background: const Color(0xFF7A6854),
          foreground: colors.surface,
        )
      : CellLook(
          background: colors.surfaceContainerHighest,
          foreground: colors.outline,
        );
}

/// The thin line between cells, and the heavy one between boxes.
Color boardLine(ColorScheme colors, {required bool heavy}) =>
    heavy ? colors.onSurface : colors.outline;

/// Fill of Crowns region [region] (0 to 7). Eight hues that also differ in
/// lightness; regions are never told apart by colour alone (see the thick
/// borders and the letters). Every [regionInk] and [regionMuted] reaches 4.5:1
/// against every fill, and the board lines and selection ring reach 3:1.
Color regionFill(Brightness brightness, int region) =>
    (brightness == Brightness.light ? _lightFills : _darkFills)[region % 8];

/// Crowns, crosses and letters on a region fill.
Color regionInk(Brightness brightness) => brightness == Brightness.light
    ? const Color(0xFF2B2118)
    : const Color(0xFFFFF4E8);

/// The calm ink of the crosses the auto-cross helper shows.
Color regionMuted(Brightness brightness) => brightness == Brightness.light
    ? const Color(0xFF574838)
    : const Color(0xFFD9CBEA);

/// The thin line between cells of a region fill, 3:1 against every fill.
Color regionLine(Brightness brightness) => brightness == Brightness.light
    ? const Color(0xFF6E604F)
    : const Color(0xFFBCAFD3);

const _lightFills = [
  Color(0xFFFFD0D0),
  Color(0xFFFFE0B0),
  Color(0xFFF4EE9E),
  Color(0xFFC6EDB8),
  Color(0xFFB4E8E0),
  Color(0xFFBFD6FF),
  Color(0xFFD8C6FF),
  Color(0xFFF3C0E2),
];

const _darkFills = [
  Color(0xFF6A2A2A),
  Color(0xFF65461A),
  Color(0xFF55531A),
  Color(0xFF2A562A),
  Color(0xFF1B5650),
  Color(0xFF2A4777),
  Color(0xFF4A3777),
  Color(0xFF692C58),
];

/// The look of a Crowns cell: its region's fill, with the usual states on top.
/// A selected cell keeps the fill and gets a heavy ring; a mistake turns the
/// cell red like everywhere else.
CellLook crownsLook(
  ColorScheme colors,
  int region, {
  bool selected = false,
  bool wrong = false,
  bool hinted = false,
  bool hintFocus = false,
  bool hintEvidence = false,
}) {
  final brightness = colors.brightness;
  if (wrong) {
    return CellLook(
      background: colors.errorContainer,
      foreground: colors.onErrorContainer,
      outline: selected ? colors.error : null,
      outlineWidth: selected ? 3 : 0,
    );
  }
  return CellLook(
    background: regionFill(brightness, region),
    foreground: regionInk(brightness),
    // The cells of an explained hint keep their fill and get a ring.
    outline: selected
        ? colors.primary
        : (hinted || hintEvidence || hintFocus ? regionInk(brightness) : null),
    outlineWidth: selected
        ? 3
        : (hintEvidence ? 3 : (hinted || hintFocus ? 2 : 0)),
  );
}

/// The look of a Bridges island: a disc with its number and a ring. A
/// satisfied island is dimmed when the helper is on (a quieter fill and a thin
/// ring, text still 4.5:1); one with too many bridges is red; the islands of an
/// explained hint get the hint fills.
CellLook islandLook(
  ColorScheme colors, {
  bool complete = false,
  bool over = false,
  bool hintFocus = false,
  bool hintEvidence = false,
}) {
  if (over) {
    return CellLook(
      background: colors.errorContainer,
      foreground: colors.onErrorContainer,
      outline: colors.error,
      outlineWidth: 3,
    );
  }
  if (hintEvidence || hintFocus) {
    final brightness = colors.brightness;
    return CellLook(
      background: hintEvidence
          ? hintEvidenceFill(brightness)
          : hintFocusFill(brightness),
      foreground: hintInk(brightness),
      outline: hintInk(brightness),
      outlineWidth: hintEvidence ? 3 : 2,
    );
  }
  if (complete) {
    return CellLook(
      background: colors.surfaceContainerHighest,
      foreground: colors.onSurfaceVariant,
      outline: colors.outline,
      outlineWidth: 1,
    );
  }
  return CellLook(
    background: colors.surface,
    foreground: colors.onSurface,
    outline: colors.onSurface,
    outlineWidth: 2,
  );
}

/// A bridge against the board: plain, [wrong] (also crossed through), or the
/// line an explained hint is about (drawn dashed).
Color bridgeInk(ColorScheme colors, {bool wrong = false, bool hint = false}) =>
    wrong ? colors.error : (hint ? colors.primary : colors.onSurface);

/// The look of a Mines cell. Hidden and open cells differ strongly in fill; a
/// mine that was opened is red with a ring. The cells of an explained hint look
/// as in the other grids, its target like a selected cell.
CellLook minesLook(
  ColorScheme colors, {
  bool open = false,
  bool mine = false,
  bool hintTarget = false,
  bool hintFocus = false,
  bool hintEvidence = false,
}) {
  if (hintTarget || hintFocus || hintEvidence) {
    return cellLook(
      colors,
      selected: hintTarget,
      hintFocus: hintFocus,
      hintEvidence: hintEvidence,
    );
  }
  if (mine) {
    return CellLook(
      background: colors.errorContainer,
      foreground: colors.onErrorContainer,
      outline: colors.error,
      outlineWidth: 3,
    );
  }
  return CellLook(
    background: open ? colors.surface : colors.primary,
    foreground: open ? colors.onSurface : colors.onPrimary,
  );
}

/// The line between Mines cells, 3:1 against the fill of the cell it edges.
Color minesLine(ColorScheme colors, {required bool open}) =>
    open ? colors.outline : colors.surface;
