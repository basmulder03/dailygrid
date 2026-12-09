import 'dart:math';

import 'package:dailygrid/ui/app.dart';
import 'package:dailygrid/ui/board_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double _luminance(Color c) {
  double lin(double v) =>
      v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b);
}

double contrast(Color a, Color b) {
  final x = _luminance(a);
  final y = _luminance(b);
  return (max(x, y) + 0.05) / (min(x, y) + 0.05);
}

void main() {
  for (final brightness in Brightness.values) {
    final colors = dailygridTheme(brightness).colorScheme;
    group('WCAG AA, ${brightness.name}', () {
      test('every cell state: text 4.5, outline 3', () {
        for (var bits = 0; bits < 256; bits++) {
          bool on(int i) => bits & (1 << i) != 0;
          final look = cellLook(
            colors,
            selected: on(0),
            wrong: on(1),
            hinted: on(2),
            sameDigit: on(3),
            peer: on(4),
            conflict: on(5),
            greyed: on(6),
            given: on(7),
          );
          expect(look.background.a, 1, reason: 'states $bits');
          expect(
            contrast(look.foreground, look.background),
            greaterThanOrEqualTo(4.5),
            reason: 'text, states $bits',
          );
          if (look.outline != null) {
            expect(
              contrast(look.outline!, look.background),
              greaterThanOrEqualTo(3),
              reason: 'outline, states $bits',
            );
          }
        }
      });

      test('board lines against the cells they separate', () {
        for (final heavy in [true, false]) {
          for (final given in [true, false]) {
            final fill = cellLook(colors, given: given).background;
            expect(
              contrast(boardLine(colors, heavy: heavy), fill),
              greaterThanOrEqualTo(3),
              reason: 'heavy $heavy given $given',
            );
          }
        }
      });

      test('Lights Out, date strip, scoreboard, buttons and focus', () {
        final pairs = <String, (Color, Color, double)>{
          'lit icon': (colors.onPrimary, colors.primary, 3),
          'unlit icon': (colors.outline, colors.surfaceContainerHighest, 3),
          'tile edge': (colors.outline, colors.surface, 3),
          'selected day': (colors.onPrimary, colors.primary, 4.5),
          'day': (colors.onSurface, colors.surface, 4.5),
          'day edge': (colors.outline, colors.surface, 3),
          'your row': (colors.onSurface, colors.secondaryContainer, 4.5),
          'subtitle': (colors.onSurfaceVariant, colors.surface, 4.5),
          'key': (colors.onSecondaryContainer, colors.secondaryContainer, 4.5),
          'active key edge': (colors.onSecondaryContainer, colors.surface, 3),
          'outlined button edge': (colors.outline, colors.surface, 3),
          'icon button': (colors.onSurfaceVariant, colors.surface, 4.5),
          'focus ring': (colors.primary, colors.surface, 3),
          'counts text': (colors.onSurfaceVariant, colors.surface, 4.5),
          'counts over': (colors.error, colors.surface, 4.5),
        };
        pairs.forEach((name, p) {
          expect(
            contrast(p.$1, p.$2),
            greaterThanOrEqualTo(p.$3),
            reason: name,
          );
        });
      });
    });
  }
}
