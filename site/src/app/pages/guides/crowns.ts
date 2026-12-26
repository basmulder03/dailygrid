import { Component } from '@angular/core';
import { GridBoard } from '../../boards/grid-board';
import { GuideEnd, cells } from './shared';

@Component({
  selector: 'app-crowns-guide',
  imports: [GridBoard, GuideEnd],
  template: `<h1 i18n="@@guide.crowns.heading">How to play Crowns</h1>
    <h2 i18n="@@guide.rules.heading">Rules</h2>
    <p i18n="@@guide.crowns.board">
      Crowns is a square grid split into coloured regions, each with a letter in its first cell and
      a thick border. Place one crown in every row, every column and every region. Crowns never
      touch, not even corner to corner. There is one solution, and you never need to guess.
    </p>
    <p i18n="@@guide.crowns.levels">
      Easy is 6 by 6 and needs only the only cell left. Medium is 7 by 7 and also needs confinement.
      Hard is 8 by 8 and also needs pairs and triples.
    </p>
    <p i18n="@@guide.crowns.mistake">
      A mistake is a crown that shares a row, column or region with another crown, or touches one.
      It is marked and counted once, only if that is still so about 2.5 seconds later or when you
      move to another cell. A crown that only differs from the solution is neither marked nor
      counted.
    </p>
    <h2 i18n="@@guide.app.heading">Controls in the app</h2>
    <p i18n="@@guide.crowns.tap">
      Tap a cell to change it: empty, cross, crown and empty again. A cross is a note for "no crown
      here" and never a mistake. Hinted cells do not change.
    </p>
    <p i18n="@@guide.crowns.swipe">
      Swipe from an empty cell to cross out every empty cell you pass, or from a cross to erase
      crosses. Crowns and hinted cells are left alone. One Undo takes back the whole swipe. Restart
      clears your crowns and notes and keeps hinted cells. Neither lowers your time, mistakes or
      hints.
    </p>
    <p i18n="@@guide.crowns.hint">
      Hint explains the next crown logic can find; Fill it in then places it and locks the cell. A
      hint counts when it is shown. A wrong entry is pointed out first.
    </p>
    <p i18n="@@guide.crowns.helpers">
      The helper "Cross out cells a crown rules out", on by default in Puzzle settings, shows a
      quiet cross in the empty cells that share a row, column or region with a crown you placed, or
      touch it. It only follows your own crowns, never the solution.
    </p>
    <h2 i18n="@@guide.techniques.heading">Techniques</h2>
    <p i18n="@@guide.crowns.diagrams">
      The diagrams are small 4 by 4 patterns. A cross marks a cell that cannot hold a crown,
      strongly shaded cells are what the reasoning uses, and a framed cell gets a crown.
    </p>
    <h3 i18n="@@hint.technique.single">Only cell left</h3>
    <p i18n="@@guide.crowns.single">
      A crown rules out its row, column, region and the cells around it. When a row, column or
      region has only one cell left, its crown goes there.
    </p>
    <figure>
      <app-grid-board
        kind="crowns"
        [size]="4"
        [values]="single"
        [regions]="quarters"
        [crosses]="[4, 5, 6]"
        [evidence]="[1]"
        [target]="7"
      />
      <figcaption i18n="@@guide.crowns.single.caption">
        The crown touches three cells of the second row, so that row's crown goes in the framed
        cell.
      </figcaption>
    </figure>
    <h3 i18n="@@hint.technique.confinement">Confinement</h3>
    <p i18n="@@guide.crowns.confinement">
      Look at the cells still open in one row, column or region. Its crown is in one of them, so any
      cell outside it that every one of them rules out cannot hold a crown.
    </p>
    <figure>
      <app-grid-board
        kind="crowns"
        [size]="4"
        [values]="empty"
        [regions]="pocket"
        [crosses]="[2, 3, 4, 5]"
        [evidence]="[0, 1]"
      />
      <figcaption i18n="@@guide.crowns.confinement.caption">
        Region A has two cells, both in the top row. Whichever holds its crown, the rest of that row
        and the two cells below A are ruled out.
      </figcaption>
    </figure>
    <h3 i18n="@@hint.technique.group">Pairs and triples</h3>
    <p i18n="@@guide.crowns.group">
      If the open cells of two regions lie in just two columns, those two crowns use up both
      columns, so no other region can use them. The same holds for three, and for any two of rows,
      columns and regions.
    </p>
    <figure>
      <app-grid-board
        kind="crowns"
        [size]="4"
        [values]="empty"
        [regions]="pairRegions"
        [crosses]="[12, 13]"
        [evidence]="[0, 1, 4, 5, 8, 9]"
      />
      <figcaption i18n="@@guide.crowns.group.caption">
        Regions A and B lie in the two left columns, so the bottom cells of those columns, which
        belong to another region, are ruled out.
      </figcaption>
    </figure>
    <app-guide-end puzzle="crowns" waits>
      <p i18n="@@guide.crowns.solver">
        In the Crowns solver, pick the size and a region, then tap or swipe over its cells, or type
        its letter. Every cell needs a region, and every region at least one cell.
      </p>
    </app-guide-end>`,
  styleUrl: './guide.css',
})
export class CrownsGuide {
  protected readonly empty = cells(16);
  protected readonly single = cells(16, { 1: 1 });
  protected readonly quarters = [0, 0, 1, 1, 0, 0, 1, 1, 2, 2, 3, 3, 2, 2, 3, 3];
  protected readonly pocket = [0, 0, 1, 1, 2, 2, 1, 1, 2, 2, 3, 3, 2, 2, 3, 3];
  protected readonly pairRegions = [0, 0, 2, 2, 0, 1, 2, 2, 1, 1, 3, 3, 3, 3, 3, 3];
}
