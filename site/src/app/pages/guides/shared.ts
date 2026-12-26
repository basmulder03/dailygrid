// What every guide shares: its diagrams' boards, its scoring and its links.
import { Component, booleanAttribute, input } from '@angular/core';
import { RouterLink } from '@angular/router';

/** A board of `length` cells with the given ones filled, for a diagram. */
export function cells(length: number, filled: Record<number, number> = {}): number[] {
  return Array.from({ length }, (_, i) => filled[i] ?? 0);
}

@Component({
  selector: 'app-guide-end',
  imports: [RouterLink],
  template: `<h2 i18n="@@guide.scoring.heading">Scoring</h2>
    @if (byMoves()) {
      <p i18n="@@guide.scoring.moves">
        Your first solve is the one that counts. The scoreboard ranks fewer moves first, then less
        time.
      </p>
    } @else {
      <p i18n="@@guide.scoring.timed">
        Your first solve is the one that counts. The scoreboard ranks by time, plus 20 s per mistake
        and 60 s per hint.
      </p>
    }
    @if (waits()) {
      <p i18n="@@guide.scoring.wait">
        The 2.5 second wait starts again with every change. Undo or Restart takes a change back
        uncounted only within 1 second of it; after that the mistake is counted first. Leaving the
        screen, a hint and a reload count it at once.
      </p>
    }
    <p i18n="@@guide.scoring.rivals">
      Rivals are simulated by the app, not real people. A result shows 3 stars for beating at least
      three quarters of them, 2 for at least half, and otherwise 1.
    </p>
    <p i18n="@@guide.scoring.unlock">
      For each puzzle and day, Easy is open, solving Easy opens Medium and solving Medium opens
      Hard. All three are open at once while each of your last 5 Hard solves of this puzzle beat at
      least half of the rivals without hints.
    </p>
    <h2 i18n="@@guide.site.heading">On this website</h2>
    <p i18n="@@guide.site.walkthroughs">
      A walkthrough plays the puzzle of a past day, from 1 December 2026 up to yesterday, hint by
      hint. Use Previous, Play or Pause, Next, Speed and the step slider. It starts by itself unless
      your device asks for reduced motion.
    </p>
    <p i18n="@@guide.site.solver">
      In the solver you enter a puzzle of your own and press Solve. Clear empties the board. With a
      keyboard, Tab reaches the board, the arrow keys move around it and Enter or Space acts like a
      tap.
    </p>
    <ng-content />
    <ul>
      <li>
        <a
          routerLink="/walkthroughs"
          [queryParams]="{ puzzle: puzzle() }"
          i18n="@@guide.link.walkthrough"
          >Watch a walkthrough</a
        >
      </li>
      <li>
        <a routerLink="/solvers" [queryParams]="{ puzzle: puzzle() }" i18n="@@guide.link.solver"
          >Open the solver</a
        >
      </li>
      <li><a routerLink="/guides" i18n="@@guide.link.all">All guides</a></li>
    </ul>`,
  styles: `
    li a {
      display: inline-flex;
      align-items: center;
      min-height: 3rem;
    }
  `,
})
export class GuideEnd {
  /** The puzzle's kind in the engine. */
  readonly puzzle = input.required<string>();
  readonly byMoves = input(false, { transform: booleanAttribute });
  /** Whether a mistake is only counted after a wait. */
  readonly waits = input(false, { transform: booleanAttribute });
}
