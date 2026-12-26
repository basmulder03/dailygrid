import { Component } from '@angular/core';
import { GridBoard } from '../../boards/grid-board';
import { GuideEnd, cells } from './shared';

@Component({
  selector: 'app-sudoku-guide',
  imports: [GridBoard, GuideEnd],
  template: `<h1 i18n="@@guide.sudoku.heading">How to play Sudoku</h1>
    <h2 i18n="@@guide.rules.heading">Rules</h2>
    <p i18n="@@guide.sudoku.board">
      Sudoku is a grid of 9 by 9 cells, split into nine boxes of 3 by 3. Some cells are already
      filled. Fill every cell so each row, column and box has the digits 1 to 9 exactly once. There
      is one solution, and you never need to guess.
    </p>
    <p i18n="@@guide.sudoku.levels">
      Easy needs only singles and has at least 36 filled cells. Medium also needs pointing, claiming
      or pairs. Hard also needs triples, X-Wing or XY-Wing.
    </p>
    <p i18n="@@guide.sudoku.mistake">
      A mistake is a digit that repeats in its row, column or box. It is marked and counted once,
      only if it still repeats about 2.5 seconds later or when you move to another cell. A digit
      that only differs from the solution is neither marked nor counted.
    </p>
    <h2 i18n="@@guide.app.heading">Controls in the app</h2>
    <p i18n="@@guide.sudoku.controls">
      Tap a cell, then a digit; Erase empties the cell. Turn on Notes to pencil in possibilities;
      notes are never mistakes. Undo takes back your last change. Restart clears your entries and
      notes and keeps hinted cells. Neither lowers your time, mistakes or hints.
    </p>
    <p i18n="@@guide.sudoku.hint">
      Hint explains the next cell logic can find; Fill it in then puts it there and locks the cell.
      A hint counts when it is shown. A wrong entry is pointed out first.
    </p>
    <p i18n="@@guide.sudoku.helpers">
      Puzzle settings has these helpers: Highlight row, column and box; Highlight the same digit;
      Disable a finished digit; Clear notes of a placed digit; and Mark duplicates.
    </p>
    <h2 i18n="@@guide.techniques.heading">Techniques</h2>
    <p i18n="@@guide.sudoku.candidates">
      A candidate is a digit a cell can still take. In the diagrams, lightly shaded cells are where
      to look or what loses a candidate, strongly shaded cells are what the reasoning uses, and a
      framed cell is the one it decides.
    </p>
    <h3 i18n="@@hint.technique.nakedSingle">Naked single</h3>
    <p i18n="@@guide.sudoku.nakedSingle">
      A cell whose row, column and box already hold eight different digits takes the ninth.
    </p>
    <figure>
      <app-grid-board
        kind="sudoku"
        [size]="9"
        [values]="naked"
        [evidence]="[36, 37, 38, 4, 13, 67, 30, 32]"
        [target]="40"
      />
      <figcaption i18n="@@guide.sudoku.nakedSingle.caption">
        The middle cell sees 1 to 8, so it is 9.
      </figcaption>
    </figure>
    <h3 i18n="@@hint.technique.hiddenSingle">Hidden single</h3>
    <p i18n="@@guide.sudoku.hiddenSingle">
      A digit that fits only one cell of a row, column or box goes there, even if that cell has
      other candidates.
    </p>
    <figure>
      <app-grid-board
        kind="sudoku"
        [size]="9"
        [values]="hidden"
        [evidence]="[0, 1, 14, 25]"
        [target]="2"
      />
      <figcaption i18n="@@guide.sudoku.hiddenSingle.caption">
        The top three rows. The 5s rule out the second and third rows of the left box, and two of
        its top cells are filled, so its 5 goes in the framed cell.
      </figcaption>
    </figure>
    <h3 i18n="@@hint.technique.pointing">Pointing</h3>
    <p i18n="@@guide.sudoku.pointing">
      If a digit's places in a box all lie on one row or column, it cannot go anywhere else on that
      line.
    </p>
    <figure>
      <app-grid-board
        kind="sudoku"
        [size]="9"
        [values]="pointing"
        [evidence]="[0, 1, 2]"
        [eliminated]="[3, 4, 5, 6, 7, 8]"
      />
      <figcaption i18n="@@guide.sudoku.pointing.caption">
        The left box can only take its 7 in the top row, so no other cell of that row can be 7.
      </figcaption>
    </figure>
    <h3 i18n="@@hint.technique.claiming">Claiming</h3>
    <p i18n="@@guide.sudoku.claiming">
      The reverse: if a digit's places on a row or column all lie in one box, it cannot go anywhere
      else in that box.
    </p>
    <figure>
      <app-grid-board
        kind="sudoku"
        [size]="9"
        [values]="claiming"
        [evidence]="[0, 1, 2]"
        [eliminated]="[9, 10, 11, 18, 19, 20]"
      />
      <figcaption i18n="@@guide.sudoku.claiming.caption">
        The top row can only take its 7 in the left box, so the rest of that box cannot be 7.
      </figcaption>
    </figure>
    <h3 i18n="@@hint.technique.nakedPair">Naked pair</h3>
    <p i18n="@@guide.sudoku.nakedPair">
      Two cells of a row, column or box that have only the same two candidates will hold those two
      digits, so no other cell there can. A naked triple is the same with three cells holding three
      digits between them.
    </p>
    <figure>
      <app-grid-board
        kind="sudoku"
        [size]="9"
        [values]="row"
        [evidence]="[0, 1]"
        [eliminated]="[4, 6]"
      />
      <figcaption i18n="@@guide.sudoku.nakedPair.caption">
        Say the two strongly shaded cells can each only be 4 or 7. Then the other empty cells of the
        row can be neither.
      </figcaption>
    </figure>
    <h3 i18n="@@hint.technique.hiddenPair">Hidden pair</h3>
    <p i18n="@@guide.sudoku.hiddenPair">
      Two digits that fit only the same two cells of a row, column or box fill those cells, so the
      cells lose their other candidates. A hidden triple is the same with three digits in three
      cells.
    </p>
    <figure>
      <app-grid-board kind="sudoku" [size]="9" [values]="row" [evidence]="[4, 6]" />
      <figcaption i18n="@@guide.sudoku.hiddenPair.caption">
        Say 4 and 7 each fit only the two shaded cells of this row. Then those cells can be nothing
        but 4 or 7.
      </figcaption>
    </figure>
    <h3 i18n="@@hint.technique.xWing">X-Wing</h3>
    <p i18n="@@guide.sudoku.xWing">
      If a digit has exactly two places in each of two rows, in the same two columns, it takes one
      of those columns in each row. So it goes nowhere else in either column. The same works with
      rows and columns swapped.
    </p>
    <figure>
      <app-grid-board
        kind="sudoku"
        [size]="9"
        [values]="empty"
        [evidence]="[11, 16, 56, 61]"
        [eliminated]="xWingCut"
      />
      <figcaption i18n="@@guide.sudoku.xWing.caption">
        Say 5 fits only the strongly shaded cells of rows 2 and 7. Then no lightly shaded cell of
        columns 3 and 8 can be 5.
      </figcaption>
    </figure>
    <h3 i18n="@@hint.technique.xyWing">XY-Wing</h3>
    <p i18n="@@guide.sudoku.xyWing">
      Take a pivot cell with candidates X and Y, and two cells it sees with candidates X and Z, and
      Y and Z. Whatever the pivot is, one of the two is Z, so a cell that sees both cannot be Z.
    </p>
    <figure>
      <app-grid-board
        kind="sudoku"
        [size]="9"
        [values]="empty"
        [evidence]="[0, 4, 36]"
        [eliminated]="[40]"
      />
      <figcaption i18n="@@guide.sudoku.xyWing.caption">
        Say the top left pivot is 1 or 2, the cell to its right 1 or 3 and the cell below it 2 or 3.
        The lightly shaded cell sees both of those, so it is not 3.
      </figcaption>
    </figure>
    <p i18n="@@guide.sudoku.harder">
      The app's hint explains singles, pointing, claiming, naked pairs and naked triples. When the
      next step needs something else, such as a hidden set, X-Wing or XY-Wing, it says Harder step
      and gives the answer for one cell.
    </p>
    <app-guide-end puzzle="sudoku" waits>
      <p i18n="@@guide.sudoku.solver">
        In the Sudoku solver, tap a cell, then a digit, or type the digits; 0, Backspace and Delete
        erase.
      </p>
    </app-guide-end>`,
  styleUrl: './guide.css',
})
export class SudokuGuide {
  protected readonly empty = cells(81);
  protected readonly naked = cells(81, { 36: 1, 37: 2, 38: 3, 4: 4, 13: 5, 67: 6, 30: 7, 32: 8 });
  protected readonly hidden = cells(27, { 0: 1, 1: 2, 14: 5, 25: 5 });
  protected readonly pointing = cells(27, { 9: 1, 10: 2, 11: 3, 18: 4, 19: 5, 20: 6 });
  protected readonly claiming = cells(27, { 3: 1, 4: 2, 5: 3, 6: 4, 7: 5, 8: 6 });
  protected readonly row = cells(9, { 2: 1, 3: 2, 5: 3, 7: 5, 8: 6 });
  /** Columns 3 and 8 without rows 2 and 7. */
  protected readonly xWingCut = [0, 2, 3, 4, 5, 7, 8].flatMap((r) => [r * 9 + 2, r * 9 + 7]);
}
