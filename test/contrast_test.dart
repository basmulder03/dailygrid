import 'dart:math';

import 'package:dailygrid/ui/accents.dart';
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
  test('the palettes', () {
    for (final (brightness, page, card, ink, secondary, highlight) in [
      (
        Brightness.light,
        0xFFFFF6E5,
        0xFFFFFFFF,
        0xFF2B2118,
        0xFF6B5A48,
        0xFFFFD466,
      ),
      (
        Brightness.dark,
        0xFF2A2140,
        0xFF3A2F57,
        0xFFFFF4E8,
        0xFFD9CBEA,
        0xFFFF9F68,
      ),
    ]) {
      final colors = dailygridTheme(brightness).colorScheme;
      expect(colors.surface, Color(page));
      expect(colors.surfaceContainerLow, Color(card));
      expect(colors.onSurface, Color(ink));
      expect(colors.onSurfaceVariant, Color(secondary));
      expect(
        brightness == Brightness.light
            ? colors.primaryContainer
            : colors.primary,
        Color(highlight),
      );
    }
  });

  for (final brightness in Brightness.values) {
    final colors = dailygridTheme(brightness).colorScheme;
    group('WCAG AA, ${brightness.name}', () {
      test('ink and secondary on page and cards, text on highlight', () {
        for (final fill in [colors.surface, colors.surfaceContainerLow]) {
          for (final ink in [colors.onSurface, colors.onSurfaceVariant]) {
            expect(contrast(ink, fill), greaterThanOrEqualTo(4.5));
          }
          for (final accent in [
            colors.primary,
            colors.secondary,
            colors.tertiary,
            colors.error,
          ]) {
            expect(contrast(accent, fill), greaterThanOrEqualTo(4.5));
          }
          expect(contrast(colors.outline, fill), greaterThanOrEqualTo(3));
        }
        for (final (ink, fill) in [
          (colors.onPrimary, colors.primary),
          (colors.onPrimaryContainer, colors.primaryContainer),
          (colors.onSecondary, colors.secondary),
          (colors.onSecondaryContainer, colors.secondaryContainer),
          (colors.onSurfaceVariant, colors.secondaryContainer),
          (colors.onTertiary, colors.tertiary),
          (colors.onTertiaryContainer, colors.tertiaryContainer),
          (colors.onError, colors.error),
          (colors.onErrorContainer, colors.errorContainer),
          (colors.onInverseSurface, colors.inverseSurface),
          (colors.inversePrimary, colors.inverseSurface),
          (colors.onSurface, colors.surfaceContainerHighest),
          (colors.onSurfaceVariant, colors.surfaceContainerHighest),
        ]) {
          expect(
            contrast(ink, fill),
            greaterThanOrEqualTo(4.5),
            reason: '$ink on $fill',
          );
        }
      });

      test('puzzle accents: icons on them; boards on the card', () {
        for (final accent in PuzzleAccent.values) {
          expect(
            contrast(accentInk(brightness), accent.of(brightness)),
            greaterThanOrEqualTo(4.5),
            reason: 'icon on ${accent.name}',
          );
        }
        // Boards sit on a card: what is drawn straight onto it.
        final card = colors.surfaceContainerLow;
        for (final ink in [
          bridgeInk(colors),
          bridgeInk(colors, wrong: true),
          bridgeInk(colors, hint: true),
          islandLook(colors, complete: true).outline!,
        ]) {
          expect(contrast(ink, card), greaterThanOrEqualTo(3));
        }
      });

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

      test('Crowns regions: text and marks 4.5, lines and ring 3', () {
        final fills = {for (var r = 0; r < 8; r++) regionFill(brightness, r)};
        expect(fills, hasLength(8), reason: 'eight different fills');
        for (var r = 0; r < 8; r++) {
          final fill = regionFill(brightness, r);
          expect(fill.a, 1);
          for (final (name, ink, min) in [
            ('crown, X and letter', regionInk(brightness), 4.5),
            ('auto cross', regionMuted(brightness), 4.5),
            ('heavy region border', boardLine(colors, heavy: true), 3.0),
            ('thin line', regionLine(brightness), 3.0),
          ]) {
            expect(
              contrast(ink, fill),
              greaterThanOrEqualTo(min),
              reason: '$name on region $r',
            );
          }
          for (var bits = 0; bits < 8; bits++) {
            final look = crownsLook(
              colors,
              r,
              selected: bits & 1 != 0,
              wrong: bits & 2 != 0,
              hinted: bits & 4 != 0,
            );
            expect(look.background.a, 1);
            expect(
              contrast(look.foreground, look.background),
              greaterThanOrEqualTo(4.5),
              reason: 'text, region $r states $bits',
            );
            if (look.outline != null) {
              expect(
                contrast(look.outline!, look.background),
                greaterThanOrEqualTo(3),
                reason: 'outline, region $r states $bits',
              );
            }
          }
        }
        // The calm cross is a different, quieter ink than the notes.
        expect(regionMuted(brightness), isNot(regionInk(brightness)));
      });

      test('Bridges islands: text 4.5, rings 3; bridges 3', () {
        for (var bits = 0; bits < 16; bits++) {
          final look = islandLook(
            colors,
            complete: bits & 1 != 0,
            over: bits & 2 != 0,
            hintFocus: bits & 4 != 0,
            hintEvidence: bits & 8 != 0,
          );
          expect(look.background.a, 1);
          expect(
            contrast(look.foreground, look.background),
            greaterThanOrEqualTo(4.5),
            reason: 'number, states $bits',
          );
          expect(
            contrast(look.outline!, look.background),
            greaterThanOrEqualTo(3),
            reason: 'ring, states $bits',
          );
        }
        // The dimmed ring still shows against the board.
        expect(
          contrast(islandLook(colors, complete: true).outline!, colors.surface),
          greaterThanOrEqualTo(3),
        );
        for (final (wrong, hint) in [
          (false, false),
          (true, false),
          (false, true),
        ]) {
          expect(
            contrast(
              bridgeInk(colors, wrong: wrong, hint: hint),
              colors.surface,
            ),
            greaterThanOrEqualTo(3),
            reason: 'bridge, wrong $wrong hint $hint',
          );
        }
      });

      test('explained hint: highlights 4.5 text and 3 rings, panel 4.5', () {
        for (var bits = 0; bits < 1024; bits++) {
          bool on(int i) => bits & (1 << i) != 0;
          final looks = [
            cellLook(
              colors,
              selected: on(0),
              wrong: on(1),
              hinted: on(2),
              sameDigit: on(3),
              peer: on(4),
              conflict: on(5),
              greyed: on(6),
              given: on(7),
              hintFocus: on(8),
              hintEvidence: on(9),
            ),
            for (var r = 0; r < 8; r++)
              crownsLook(
                colors,
                r,
                selected: on(0),
                wrong: on(1),
                hinted: on(2),
                hintFocus: on(8),
                hintEvidence: on(9),
              ),
          ];
          for (final look in looks) {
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
        }
        final focus = hintFocusFill(brightness);
        final evidence = hintEvidenceFill(brightness);
        expect(focus, isNot(evidence));
        final pairs = <String, (Color, Color, double)>{
          'focus text': (hintInk(brightness), focus, 4.5),
          'evidence text': (hintInk(brightness), evidence, 4.5),
          'evidence against the board': (evidence, colors.surface, 1.0),
          'panel text': (colors.onSurface, colors.surfaceContainerHigh, 4.5),
          'panel edge': (colors.outline, colors.surfaceContainerHigh, 3),
          'fill button': (colors.onPrimary, colors.primary, 4.5),
          'close button': (colors.primary, colors.surfaceContainerHigh, 4.5),
        };
        pairs.forEach((name, p) {
          expect(
            contrast(p.$1, p.$2),
            greaterThanOrEqualTo(p.$3),
            reason: name,
          );
        });
      });

      test('Mines cells: text 4.5; lines, ring and hidden against open 3', () {
        for (final open in [true, false]) {
          final look = minesLook(colors, open: open);
          expect(
            contrast(look.foreground, look.background),
            greaterThanOrEqualTo(4.5),
            reason: 'number or flag, open $open',
          );
          expect(
            contrast(minesLine(colors, open: open), look.background),
            greaterThanOrEqualTo(3),
            reason: 'line, open $open',
          );
        }
        for (var bits = 1; bits < 8; bits++) {
          final look = minesLook(
            colors,
            hintTarget: bits & 1 != 0,
            hintFocus: bits & 2 != 0,
            hintEvidence: bits & 4 != 0,
          );
          expect(
            contrast(look.foreground, look.background),
            greaterThanOrEqualTo(4.5),
            reason: 'hint text, states $bits',
          );
          expect(
            contrast(look.outline!, look.background),
            greaterThanOrEqualTo(3),
            reason: 'hint ring, states $bits',
          );
        }
        final mine = minesLook(colors, mine: true);
        expect(
          contrast(mine.foreground, mine.background),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          contrast(mine.outline!, mine.background),
          greaterThanOrEqualTo(3),
        );
        expect(
          contrast(
            minesLook(colors).background,
            minesLook(colors, open: true).background,
          ),
          greaterThanOrEqualTo(3),
        );
      });

      test('Lights Out, date strip, scoreboard, buttons and focus', () {
        final lit = lightLook(colors, on: true);
        final unlit = lightLook(colors, on: false);
        final selected = highlightLook(colors);
        expect(
          selected.background,
          Color(brightness == Brightness.light ? 0xFFFFD466 : 0xFFFF9F68),
        );
        expect(lit.background, selected.background);
        expect(
          _luminance(lit.background),
          greaterThan(_luminance(unlit.background)),
        );
        final streak = streakLook(colors);
        final pairs = <String, (Color, Color, double)>{
          'streak': (streak.foreground, streak.background, 4.5),
          'streak edge': (
            streak.outline ?? streak.background,
            colors.surface,
            3,
          ),
          'lit icon': (lit.foreground, lit.background, 4.5),
          'unlit icon': (unlit.foreground, unlit.background, 3),
          'lit against unlit': (lit.background, unlit.background, 3),
          // The tile's own edge: against the page, and against a lit fill by
          // day (by night the fill itself stands out from the page).
          'lit edge': (colors.outline, colors.surface, 3),
          if (brightness == Brightness.light)
            'lit edge against fill': (colors.outline, lit.background, 3)
          else
            'lit fill against page': (lit.background, colors.surface, 3),
          'hint ring against the page': (colors.tertiary, colors.surface, 3),
          'selected day edge': (
            selected.outline ?? selected.background,
            colors.surface,
            3,
          ),
          'tile edge': (colors.outline, colors.surface, 3),
          'selected day': (selected.foreground, selected.background, 4.5),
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
