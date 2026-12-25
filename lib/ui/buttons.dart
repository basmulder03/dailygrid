import 'package:flutter/material.dart';

/// Corner radius shared by every button (never a pill).
const double buttonRadius = 8;

/// Smallest touch target, in logical pixels.
const double buttonMinSize = 48;

const _minimum = Size(buttonMinSize, buttonMinSize);

OutlinedBorder _shape() =>
    RoundedRectangleBorder(borderRadius: BorderRadius.circular(buttonRadius));

ButtonStyle _base(ColorScheme colors) => ButtonStyle(
  elevation: const WidgetStatePropertyAll(0),
  shadowColor: const WidgetStatePropertyAll(Colors.transparent),
  minimumSize: const WidgetStatePropertyAll(_minimum),
  tapTargetSize: MaterialTapTargetSize.padded,
  shape: WidgetStatePropertyAll(_shape()),
  textStyle: const WidgetStatePropertyAll(
    TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w600),
  ),
  side: WidgetStateProperty.resolveWith(
    (states) => states.contains(WidgetState.focused)
        ? BorderSide(color: colors.primary, width: 2)
        : null,
  ),
  overlayColor: WidgetStateProperty.resolveWith((states) {
    final base = states.contains(WidgetState.pressed)
        ? 0.16
        : states.contains(WidgetState.focused)
        ? 0.12
        : states.contains(WidgetState.hovered)
        ? 0.08
        : 0.0;
    return colors.onSurface.withValues(alpha: base);
  }),
);

/// Compact style for the number pad keys: the same look with tight padding so
/// nine keys fit in a row (the label scales down instead of clipping).
final ButtonStyle keyButtonStyle = FilledButton.styleFrom(
  padding: EdgeInsets.zero,
);

/// Applies the shared button themes to [base].
ThemeData withButtonThemes(ThemeData base) {
  final colors = base.colorScheme;
  final style = _base(colors);
  final disabledFg = WidgetStateProperty.resolveWith<Color?>(
    (states) => states.contains(WidgetState.disabled)
        ? colors.onSurface.withValues(alpha: 0.38)
        : null,
  );
  return base.copyWith(
    filledButtonTheme: FilledButtonThemeData(
      style: style.copyWith(
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled)
              ? colors.onSurface.withValues(alpha: 0.38)
              : colors.onSecondaryContainer,
        ),
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled)
              ? colors.onSurface.withValues(alpha: 0.12)
              : colors.secondaryContainer,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: style.copyWith(
        foregroundColor: disabledFg,
        side: WidgetStateProperty.resolveWith(
          (s) => BorderSide(
            color: s.contains(WidgetState.disabled)
                ? colors.onSurface.withValues(alpha: 0.12)
                : s.contains(WidgetState.focused)
                ? colors.primary
                : colors.outline,
            width: s.contains(WidgetState.focused) ? 2 : 1,
          ),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: style.copyWith(foregroundColor: disabledFg),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: style.copyWith(
        foregroundColor: disabledFg,
        textStyle: null,
        minimumSize: const WidgetStatePropertyAll(_minimum),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: style.copyWith(
        textStyle: null,
        shape: WidgetStatePropertyAll(_shape()),
        side: WidgetStatePropertyAll(BorderSide(color: colors.outline)),
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? colors.secondaryContainer
              : null,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled)
              ? colors.onSurface.withValues(alpha: 0.38)
              : s.contains(WidgetState.selected)
              ? colors.onSecondaryContainer
              : colors.onSurface,
        ),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(buttonRadius),
      ),
    ),
  );
}
