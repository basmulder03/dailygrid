import { Component } from '@angular/core';
import { GridBoard } from '../../boards/grid-board';
import { GuideEnd, cells } from './shared';

@Component({
  selector: 'app-takuzu-guide',
  imports: [GridBoard, GuideEnd],
  template: `<h1 i18n="@@guide.takuzu.heading">How to play Takuzu</h1>
    <h2 i18n="@@guide.rules.heading">Rules</h2>
    <p i18n="@@guide.takuzu.board">
      Takuzu is a square grid of 0s and 1s. Some cells are already filled. Fill every cell so that
      no row or column has three equal symbols next to each other, each has as many 0s as 1s, and no
      two rows are the same, nor two columns. There is one solution.
    </p>
    <p i18n="@@guide.takuzu.levels">
      Easy is 6 by 6 and needs only pairs and sandwiches. Medium is 8 by 8 and also needs count
      balance. Hard is 10 by 10 and also needs unique lines or balance elimination.
    </p>
    <p i18n="@@guide.takuzu.mistake">
      A mistake is an entry that breaks a rule: three in a row, too many 0s or 1s in a row or
      column, or two identical full rows or columns. It is marked and counted once, only if the
      break is still there about 2.5 seconds later or when you move to another cell. A symbol that
      only differs from the solution is neither marked nor counted.
    </p>
    <h2 i18n="@@guide.app.heading">Controls in the app</h2>
    <p i18n="@@guide.takuzu.controls">
      Tap a cell to change it: empty, 0, 1 and empty again. Given and hinted cells do not change.
      There are no number keys and no swipe. Undo takes back your last change. Restart clears your
      entries and keeps hinted cells. Neither lowers your time, mistakes or hints.
    </p>
    <p i18n="@@guide.takuzu.hint">
      Hint explains the next cell logic can find; Fill it in then puts it there and locks the cell.
      A hint counts when it is shown. A wrong entry is pointed out first.
    </p>
    <p i18n="@@guide.takuzu.helpers">
      Puzzle settings has these helpers: Highlight row and column; Show remaining 0s and 1s; Mark
      completed rows and columns; and Mark three in a row.
    </p>
    <h2 i18n="@@guide.techniques.heading">Techniques</h2>
    <p i18n="@@guide.takuzu.diagrams">
      The diagrams show a row or two of a 6 by 6 board. Strongly shaded cells are what the reasoning
      uses, and a framed cell is the one it decides. Each technique works on columns too.
    </p>
    <h3 i18n="@@hint.technique.pairs">Pairs</h3>
    <p i18n="@@guide.takuzu.pairs">
      Two equal symbols side by side: the cell on either side of them takes the other symbol.
    </p>
    <figure>
      <app-grid-board
        kind="takuzu"
        [size]="6"
        [values]="pairs"
        [givens]="pairs"
        [evidence]="[1, 2]"
        [target]="3"
      />
      <figcaption i18n="@@guide.takuzu.pairs.caption">
        After two 0s the framed cell must be 1, and so must the first cell.
      </figcaption>
    </figure>
    <h3 i18n="@@hint.technique.sandwich">Sandwich</h3>
    <p i18n="@@guide.takuzu.sandwich">
      Two equal symbols with one empty cell between them: that cell takes the other symbol.
    </p>
    <figure>
      <app-grid-board
        kind="takuzu"
        [size]="6"
        [values]="sandwich"
        [givens]="sandwich"
        [evidence]="[1, 3]"
        [target]="2"
      />
      <figcaption i18n="@@guide.takuzu.sandwich.caption">
        Between two 0s the framed cell must be 1.
      </figcaption>
    </figure>
    <h3 i18n="@@hint.technique.balance">Count balance</h3>
    <p i18n="@@guide.takuzu.balance">
      A row that already has half its cells in one symbol takes the other symbol in every cell left.
    </p>
    <figure>
      <app-grid-board
        kind="takuzu"
        [size]="6"
        [values]="balance"
        [givens]="balance"
        [evidence]="[0, 2, 5]"
        [target]="3"
      />
      <figcaption i18n="@@guide.takuzu.balance.caption">
        The row has all three of its 1s, so the framed cell is 0.
      </figcaption>
    </figure>
    <h3 i18n="@@hint.technique.uniqueLines">Unique lines</h3>
    <p i18n="@@guide.takuzu.uniqueLines">
      A row with two empty cells that need one 0 and one 1 must not end up the same as a full row.
      If one way round would copy it, fill the cells the other way round.
    </p>
    <figure>
      <app-grid-board
        kind="takuzu"
        [size]="6"
        [values]="unique"
        [givens]="unique"
        [evidence]="[0, 1, 2, 3, 4, 5]"
        [target]="8"
      />
      <figcaption i18n="@@guide.takuzu.uniqueLines.caption">
        Putting 1 in the framed cell would make the second row the same as the first, so it is 0 and
        the other empty cell is 1.
      </figcaption>
    </figure>
    <h3 i18n="@@hint.technique.elimination">Balance elimination</h3>
    <p i18n="@@guide.takuzu.elimination">
      Try a symbol that would be the last one of its kind in the row. Every other empty cell would
      then take the other symbol. If that makes three in a row, the cell takes the other symbol.
    </p>
    <figure>
      <app-grid-board
        kind="takuzu"
        [size]="6"
        [values]="elimination"
        [givens]="elimination"
        [evidence]="[0, 3, 5]"
        [target]="1"
      />
      <figcaption i18n="@@guide.takuzu.elimination.caption">
        A 0 in the framed cell would be the third 0, leaving three 1s in the other cells, side by
        side. So it is 1.
      </figcaption>
    </figure>
    <app-guide-end puzzle="takuzu" waits>
      <p i18n="@@guide.takuzu.solver">
        In the Takuzu solver, pick the size, then tap a cell to change it.
      </p>
    </app-guide-end>`,
  styleUrl: './guide.css',
})
export class TakuzuGuide {
  // A value is one more than the symbol it shows; 0 is empty.
  protected readonly pairs = cells(6, { 1: 1, 2: 1 });
  protected readonly sandwich = cells(6, { 1: 1, 3: 1 });
  protected readonly balance = [2, 1, 2, 0, 1, 2];
  protected readonly unique = [1, 2, 2, 1, 1, 2, 1, 2, 0, 1, 0, 2];
  protected readonly elimination = [1, 0, 0, 2, 0, 1];
}
