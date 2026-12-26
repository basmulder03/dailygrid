import { Component } from '@angular/core';
import { LightsOutBoard } from '../../boards/lights-out-board';
import { GuideEnd, cells } from './shared';

@Component({
  selector: 'app-lights-out-guide',
  imports: [GuideEnd, LightsOutBoard],
  template: `<h1 i18n="@@guide.lightsOut.heading">How to play Lights Out</h1>
    <h2 i18n="@@guide.rules.heading">Rules</h2>
    <p i18n="@@guide.lightsOut.board">
      Lights Out is a square of 25 lights. Some are on, some are off. Goal: turn every light off.
    </p>
    <p i18n="@@guide.lightsOut.tap">
      Tap a light to flip it together with the lights directly above, below, left and right of it:
      on turns off, and off turns on. Diagonal lights do not change. At an edge there are fewer
      neighbours.
    </p>
    <figure>
      <app-lights-out-board [values]="plus" [target]="12" />
      <figcaption i18n="@@guide.lightsOut.tapCaption">
        Tapping the framed middle light of a dark board turns on these five.
      </figcaption>
    </figure>
    <p i18n="@@guide.lightsOut.bands">
      The fewest possible moves are 4 to 6 on Easy, 8 to 10 on Medium and 12 to 14 on Hard.
    </p>
    <h2 i18n="@@guide.app.heading">Controls in the app</h2>
    <p i18n="@@guide.lightsOut.controls">
      Tap a light to play it. Undo takes back your last tap and counts as a move. Restart brings
      back the starting board; time and moves carry on. Hint marks a light that is part of a
      shortest way to finish; Fill it in taps it and Close leaves the board. Each hint shown adds 2
      moves, whether you fill it in or close it.
    </p>
    <h2 i18n="@@guide.techniques.heading">Techniques</h2>
    <h3 i18n="@@guide.lightsOut.order.title">Order does not matter</h3>
    <p i18n="@@guide.lightsOut.order.body">
      Each light ends up flipped once for every tap on it or beside it, in whatever order. Two taps
      on the same light cancel out, so no solution needs to tap a light twice.
    </p>
    <h3 i18n="@@guide.lightsOut.chase.title">Light chasing</h3>
    <p i18n="@@guide.lightsOut.chase.body">
      Go through the second row and tap each light whose neighbour above is on. The top row is then
      dark. Do the same for the third, fourth and fifth rows. Now only the bottom row can still have
      lights on. This always gets that far, but it is usually not the shortest way.
    </p>
    <figure>
      <app-lights-out-board [values]="chase" [evidence]="[1]" [target]="6" />
      <figcaption i18n="@@guide.lightsOut.chase.caption">
        The light in row 1, column 2 is on, so tap the framed light right below it. That turns the
        upper one off and flips the other lights around the tap.
      </figcaption>
    </figure>
    <h3 i18n="@@guide.lightsOut.bottom.title">Finishing the bottom row</h3>
    <p i18n="@@guide.lightsOut.bottom.body">
      Call the columns A to E. Find the lights left on in the bottom row below, tap the listed
      lights in the top row, then chase again. The board ends up dark.
    </p>
    <ul>
      <li i18n="@@guide.lightsOut.bottom.ae">On: A, E. Tap: A, B.</li>
      <li i18n="@@guide.lightsOut.bottom.bd">On: B, D. Tap: A, D.</li>
      <li i18n="@@guide.lightsOut.bottom.abc">On: A, B, C. Tap: B.</li>
      <li i18n="@@guide.lightsOut.bottom.cde">On: C, D, E. Tap: D.</li>
      <li i18n="@@guide.lightsOut.bottom.acd">On: A, C, D. Tap: E.</li>
      <li i18n="@@guide.lightsOut.bottom.bce">On: B, C, E. Tap: A.</li>
      <li i18n="@@guide.lightsOut.bottom.abde">On: A, B, D, E. Tap: C.</li>
    </ul>
    <figure>
      <app-lights-out-board [values]="bottom" [presses]="[0, 1]" />
      <figcaption i18n="@@guide.lightsOut.bottom.caption">
        A and E are left on below, so tap the two ringed lights in the top row and chase again.
      </figcaption>
    </figure>
    <h3 i18n="@@guide.lightsOut.shortest.title">Shortest way</h3>
    <p i18n="@@guide.lightsOut.shortest.body">
      The app's hint and the website's solver work out a shortest way from the board as it is, by
      calculation. A hint names one light of it and gives no reasoning, because there is no
      step-by-step deduction to tell.
    </p>
    <app-guide-end puzzle="lightsout" byMoves>
      <p i18n="@@guide.lightsOut.solver">
        In the Lights Out solver, a tap switches only that one light on or off. Not every board you
        can enter can be solved; if it can, the lights to press are ringed.
      </p>
    </app-guide-end>`,
  styleUrl: './guide.css',
})
export class LightsOutGuide {
  protected readonly plus = cells(25, { 7: 1, 11: 1, 12: 1, 13: 1, 17: 1 });
  protected readonly chase = cells(25, { 1: 1 });
  protected readonly bottom = cells(25, { 20: 1, 24: 1 });
}
