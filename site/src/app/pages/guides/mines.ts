import { Component } from '@angular/core';
import { MinesBoard } from '../../boards/mines-board';
import { GuideEnd } from './shared';

@Component({
  selector: 'app-mines-guide',
  imports: [GuideEnd, MinesBoard],
  template: `<h1 i18n="@@guide.mines.heading">How to play Mines</h1>
    <h2 i18n="@@guide.rules.heading">Rules</h2>
    <p i18n="@@guide.mines.board">
      Mines is a grid of covered cells, some of which hide a mine. Open every cell that has no mine.
      A number says how many mines are in the cells around it, corners included. Some cells are open
      from the start, and from there you never need to guess.
    </p>
    <p i18n="@@guide.mines.levels">
      Easy is 8 by 8 with 10 mines, medium 8 by 10 with 15, hard 9 by 11 with 20. Easy needs only
      one number at a time, medium also two numbers together, and hard also three numbers or the
      count of mines left.
    </p>
    <p i18n="@@guide.mines.mistake">Opening a mine counts as one mistake, and the game goes on.</p>
    <h2 i18n="@@guide.app.heading">Controls in the app</h2>
    <p i18n="@@guide.mines.controls">
      Tap a cell to open it. Press and hold to flag a cell you think is a mine, and hold again to
      remove the flag. Tapping a flagged cell does nothing. Undo only takes back flags you placed:
      an opened cell stays open. Restart covers your cells again and removes your flags, but keeps
      hinted cells. Neither lowers your time, mistakes or hints.
    </p>
    <p i18n="@@guide.mines.hint">
      Hint explains a cell that logic can decide, or points at a wrong flag. Fill it in then opens
      the cell, or flags it if it is a mine, and locks it. A hint counts when it is shown.
    </p>
    <h2 i18n="@@guide.techniques.heading">Techniques</h2>
    <p i18n="@@guide.mines.diagrams">
      In the diagrams a flag marks a cell that is certainly a mine and a tick a cell that is
      certainly safe. Strongly shaded numbers are the ones used.
    </p>
    <h3 i18n="@@hint.mines.single.title">One number</h3>
    <p i18n="@@guide.mines.single">
      If a number already touches that many known mines, every other covered cell around it is safe.
      If the covered cells around it are just as many as the mines it still lacks, they are all
      mines.
    </p>
    <figure>
      <app-mines-board
        [width]="2"
        [mines]="1"
        [view]="[1, 1, 1, -1]"
        [mined]="[3]"
        [evidence]="[0]"
      />
      <figcaption i18n="@@guide.mines.single.caption">
        The 1 touches only one covered cell, so the mine is there.
      </figcaption>
    </figure>
    <h3 i18n="@@hint.mines.pair.title">Two numbers</h3>
    <p i18n="@@guide.mines.pair">
      Take two numbers that share covered cells and think through every way of placing mines that
      fits both. A cell that is the same in all of them is decided.
    </p>
    <figure>
      <app-mines-board
        [width]="3"
        [mines]="1"
        [view]="[-1, -1, -1, 1, 1, -1]"
        [safe]="[2, 5]"
        [evidence]="[3, 4]"
      />
      <figcaption i18n="@@guide.mines.pair.caption">
        The left 1 puts one mine in the two top left cells. That is already the one mine of the
        middle 1, so the two cells on the right are safe.
      </figcaption>
    </figure>
    <h3 i18n="@@hint.mines.triple.title">Three numbers</h3>
    <p i18n="@@guide.mines.triple">
      The same with one number and two more that share covered cells with it. A hint is titled
      Numbers together when it also has to prove some of your flags first.
    </p>
    <h3 i18n="@@hint.mines.total.title">Mines left</h3>
    <p i18n="@@guide.mines.total">
      Near the end, the number of mines left decides cells too: every way of placing them must fit
      all the numbers.
    </p>
    <figure>
      <app-mines-board
        [width]="4"
        [mines]="1"
        [view]="[-1, 1, -1, -1]"
        [safe]="[3]"
        [evidence]="[1]"
      />
      <figcaption i18n="@@guide.mines.total.caption">
        There is one mine in all, and the 1 says it is right beside it. So the last cell is safe.
      </figcaption>
    </figure>
    <app-guide-end puzzle="mines">
      <p i18n="@@guide.mines.solver">
        In the Mines solver, set the width, height and number of mines, tap an open cell, then the
        number it shows. Leave covered cells empty. The answer marks the cells that are certainly
        safe or mines.
      </p>
    </app-guide-end>`,
  styleUrl: './guide.css',
})
export class MinesGuide {}
