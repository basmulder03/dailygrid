import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/sudoku_kind.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'pump.dart';

Future<void> _openSudoku(WidgetTester tester, {double textScale = 1}) async {
  final model = await pumpPhone(
    tester,
    prefs: {'seen|howto|sudoku': true},
    textScale: textScale,
  );
  await tester.runAsync(
    () => model.dailies.load(
      sudokuKind,
      const CalendarDate(2026, 12, 8),
      Difficulty.easy,
    ),
  );
  await openDifficulty(tester, sudokuKind.id);
  await tapAndSettle(tester, find.byKey(const ValueKey('difficulty-easy')));
}

void main() {
  final notes = find.byTooltip('Notes');

  Finder inButton(Finder finder) => find.descendant(
    of: find.ancestor(of: notes, matching: find.byType(IconButton)),
    matching: finder,
  );

  Color? fill(WidgetTester tester) =>
      tester.widget<Material>(inButton(find.byType(Material))).color;

  testWidgets('the Notes button shows and says whether it is on', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _openSudoku(tester);
    await tester.ensureVisible(notes);
    await tester.pumpAndSettle();

    void expectState({required bool on}) {
      expect(
        tester.getSemantics(notes),
        isSemantics(
          tooltip: 'Notes',
          isButton: true,
          hasToggledState: true,
          isToggled: on,
          hasSelectedState: false,
          hasTapAction: true,
        ),
      );
      expect(fill(tester)!.a, on ? 1 : 0);
      expect(inButton(find.byIcon(Icons.check)), findsExactly(on ? 1 : 0));
      expect(inButton(find.byIcon(Icons.edit)), findsExactly(on ? 1 : 0));
      expect(
        inButton(find.byIcon(Icons.edit_outlined)),
        findsExactly(on ? 0 : 1),
      );
    }

    expectState(on: false);
    await tapAndSettle(tester, notes);
    expectState(on: true);
    await tapAndSettle(tester, notes);
    expectState(on: false);
    semantics.dispose();
  });

  for (final textScale in [1.0, 2.0]) {
    testWidgets('notes keep off the cell edges, text x$textScale', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _openSudoku(tester, textScale: textScale);
      var index = 0;
      Finder cell() => find.byKey(ValueKey('cell-$index'));
      while (!tester.getSemantics(cell()).label.contains('empty')) {
        index++;
      }
      await tapAndSettle(tester, notes);
      await tapAndSettle(tester, cell());
      // The corners of the 3x3 block of notes.
      const corners = ['1', '3', '7', '9'];
      for (final digit in corners) {
        await tapAndSettle(tester, find.byKey(ValueKey('key-$digit')));
      }
      final box = tester.getRect(cell());
      for (final digit in corners) {
        final note = tester.getRect(
          find.descendant(of: cell(), matching: find.text(digit)),
        );
        expect(note.left - box.left, greaterThanOrEqualTo(3), reason: digit);
        expect(note.top - box.top, greaterThanOrEqualTo(3), reason: digit);
        expect(box.right - note.right, greaterThanOrEqualTo(3), reason: digit);
        expect(
          box.bottom - note.bottom,
          greaterThanOrEqualTo(3),
          reason: digit,
        );
        // Still big enough to read.
        expect(note.height, greaterThanOrEqualTo(9), reason: digit);
      }
      semantics.dispose();
    });
  }
}
