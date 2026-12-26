import { Component } from '@angular/core';
import { BridgesBoard } from '../../boards/bridges-board';
import { GuideEnd } from './shared';

@Component({
  selector: 'app-bridges-guide',
  imports: [BridgesBoard, GuideEnd],
  template: `<h1 i18n="@@guide.bridges.heading">How to play Bridges</h1>
    <h2 i18n="@@guide.rules.heading">Rules</h2>
    <p i18n="@@guide.bridges.board">
      Bridges is a sea of numbered islands. Join the islands with straight bridges, across or down,
      so that each island has as many bridges as its number. At most two bridges join the same pair,
      bridges never cross, and in the end you can get from every island to every other. There is one
      solution, and you never need to guess.
    </p>
    <p i18n="@@guide.bridges.levels">
      Easy is 7 by 7 and needs only the island count. Medium is 9 by 9 and also needs neighbour
      limits. Hard is 10 by 10 and also needs only links and closed groups.
    </p>
    <p i18n="@@guide.bridges.mistake">
      A mistake is an island with more bridges than its number, or a group of full islands cut off
      from the rest. It is marked and counted once, only if it is still so about 2.5 seconds later
      or when you go to another line. A line that only differs from the solution is neither marked
      nor counted.
    </p>
    <h2 i18n="@@guide.app.heading">Controls in the app</h2>
    <p i18n="@@guide.bridges.controls">
      Tap between two islands to change the bridges there: one, two, none. Or drag from an island
      towards its neighbour to add one. Undo takes back your last change. Restart clears your
      bridges and keeps hinted ones. Neither lowers your time, mistakes or hints.
    </p>
    <p i18n="@@guide.bridges.hint">
      Hint explains the next bridge logic can find; Fill it in then builds it and locks it there. A
      hint counts when it is shown. A line with too many bridges is pointed out first.
    </p>
    <p i18n="@@guide.bridges.helpers">
      The helper "Dim finished islands" in Puzzle settings fades an island once it has as many
      bridges as its number. It only counts your own bridges, never the solution.
    </p>
    <h2 i18n="@@guide.techniques.heading">Techniques</h2>
    <p i18n="@@guide.bridges.diagrams">
      A dashed line beside two islands marks the line a diagram is about. A step often says that a
      line holds at least so many bridges, without yet saying how many in all.
    </p>
    <h3 i18n="@@hint.bridges.count.title">Island count</h3>
    <p i18n="@@guide.bridges.count">
      Count what an island's open lines can take: up to two each, none if the neighbour is full or a
      bridge crosses. If the other lines cannot make up the number, this line must take the rest.
    </p>
    <figure>
      <app-bridges-board
        [size]="3"
        [islands]="[0, 2, 6]"
        [numbers]="[4, 2, 2]"
        [edges]="pair"
        [crossing]="[[], []]"
        [bridges]="[2, 2]"
      />
      <figcaption i18n="@@guide.bridges.count.caption">
        The 4 has only two lines, so both take two bridges.
      </figcaption>
    </figure>
    <h3 i18n="@@hint.bridges.capacity.title">Neighbour limits</h3>
    <p i18n="@@guide.bridges.capacity">
      A line also takes no more than the island at its other end still needs. Two 1s are never
      joined, nor two 2s twice, as the pair would be cut off.
    </p>
    <figure>
      <app-bridges-board
        [size]="3"
        [islands]="[0, 2, 6]"
        [numbers]="[3, 1, 3]"
        [edges]="pair"
        [crossing]="[[], []]"
        [bridges]="[0, 0]"
        [hintEdge]="1"
      />
      <figcaption i18n="@@guide.bridges.capacity.caption">
        The line to the 1 takes at most one, so the marked line below the top left 3 has at least
        two.
      </figcaption>
    </figure>
    <h3 i18n="@@hint.bridges.cut.title">Only link</h3>
    <p i18n="@@guide.bridges.cut">
      All islands must be connected. If a line is the only one that can still join one part of the
      board to the rest, it has at least one bridge.
    </p>
    <figure>
      <app-bridges-board
        [size]="5"
        [islands]="[0, 10, 12, 22]"
        [numbers]="[1, 2, 2, 1]"
        [edges]="chain"
        [crossing]="[[], [], []]"
        [bridges]="[0, 0, 0]"
        [hintEdge]="1"
      />
      <figcaption i18n="@@guide.bridges.cut.caption">
        The marked line is the only way from the two left islands to the two others.
      </figcaption>
    </figure>
    <h3 i18n="@@hint.bridges.group.title">Closed group</h3>
    <p i18n="@@guide.bridges.group">
      A line takes no bridges that would give every island of a group its full number while other
      islands remain outside. Count again with that limit.
    </p>
    <figure>
      <app-bridges-board
        [size]="5"
        [islands]="[0, 2, 4, 10, 12, 14]"
        [numbers]="[1, 2, 1, 1, 3, 2]"
        [edges]="branches"
        [crossing]="[[], [], [], [], [], [], []]"
        [bridges]="[1, 0, 0, 0, 0, 0, 0]"
        [hintEdge]="2"
      />
      <figcaption i18n="@@guide.bridges.group.caption">
        The top 2 needs one more. A bridge to the right 1 would finish a group of three on its own,
        so it goes down the marked line.
      </figcaption>
    </figure>
    <app-guide-end puzzle="bridges" waits>
      <p i18n="@@guide.bridges.solver">
        In the Bridges solver, pick the size, tap a cell, then the number of the island there, from
        1 to 8; 0 erases.
      </p>
    </app-guide-end>`,
  styleUrl: './guide.css',
})
export class BridgesGuide {
  protected readonly pair: [number, number][] = [
    [0, 1],
    [0, 2],
  ];
  protected readonly chain: [number, number][] = [
    [0, 1],
    [1, 2],
    [2, 3],
  ];
  protected readonly branches: [number, number][] = [
    [0, 1],
    [1, 2],
    [1, 4],
    [0, 3],
    [3, 4],
    [2, 5],
    [4, 5],
  ];
}
