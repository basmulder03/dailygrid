// Plays the steps of one walkthrough: the board before each hint, its highlights and its sentence.
import { DOCUMENT } from '@angular/common';
import { Component, computed, effect, inject, input, linkedSignal, signal } from '@angular/core';
import { BridgesBoard } from '../boards/bridges-board';
import { GridBoard } from '../boards/grid-board';
import { LightsOutBoard } from '../boards/lights-out-board';
import { MinesBoard } from '../boards/mines-board';
import { Kind, Layouts, Walkthrough } from '../engine';
import { HintText, HintWords } from '../hints/hint-text';

export type Loaded = {
  [K in Kind]: { kind: K; layout: Layouts[K]; walkthrough: Walkthrough<K> };
}[Kind];

@Component({
  selector: 'app-walkthrough-player',
  imports: [BridgesBoard, GridBoard, LightsOutBoard, MinesBoard],
  template: `@let now = view();
    @let hint = now.hint;
    @if (now.lights; as board) {
      <app-lights-out-board
        [values]="board"
        [target]="hint?.cell ?? null"
        [focus]="hint?.focus ?? []"
        [evidence]="hint?.evidence ?? []"
        [eliminated]="hint?.eliminated ?? []"
      />
    } @else if (now.grid; as grid) {
      <app-grid-board
        [kind]="grid.kind"
        [size]="grid.size"
        [values]="grid.values"
        [givens]="grid.givens"
        [regions]="grid.regions"
        [target]="hint?.cell ?? null"
        [focus]="hint?.focus ?? []"
        [evidence]="hint?.evidence ?? []"
        [eliminated]="hint?.eliminated ?? []"
      />
    } @else if (now.mines; as mines) {
      <app-mines-board
        [width]="mines.width"
        [mines]="mines.mines"
        [view]="mines.view"
        [flags]="mines.flags"
        [target]="hint?.cell ?? null"
        [focus]="hint?.focus ?? []"
        [evidence]="hint?.evidence ?? []"
        [eliminated]="hint?.eliminated ?? []"
      />
    } @else if (now.bridges; as bridges) {
      <app-bridges-board
        [size]="bridges.size"
        [islands]="bridges.islands"
        [numbers]="bridges.numbers"
        [edges]="bridges.edges"
        [crossing]="bridges.crossing"
        [bridges]="bridges.counts"
        [hintEdge]="bridges.hintEdge"
        [focus]="hint?.focus ?? []"
        [evidence]="hint?.evidence ?? []"
        [eliminated]="hint?.eliminated ?? []"
      />
    }
    <div class="controls">
      <button type="button" [disabled]="step() === 0" (click)="show(step() - 1)">
        <ng-container i18n="@@player.previous">Previous</ng-container>
      </button>
      <button type="button" class="play" (click)="toggle()">
        @if (playing()) {
          <ng-container i18n="@@player.pause">Pause</ng-container>
        } @else {
          <ng-container i18n="@@player.play">Play</ng-container>
        }
      </button>
      <button type="button" [disabled]="step() === total()" (click)="show(step() + 1)">
        <ng-container i18n="@@player.next">Next</ng-container>
      </button>
      <label>
        <ng-container i18n="@@player.speed">Speed</ng-container>
        <select (change)="speed.set(+$any($event.target).value)">
          @for (option of speeds; track option) {
            <option [value]="option" [selected]="option === speed()">{{ option }}×</option>
          }
        </select>
      </label>
      <input
        type="range"
        min="0"
        aria-label="Step"
        i18n-aria-label="@@player.slider"
        [max]="total()"
        [value]="step()"
        [attr.aria-valuetext]="progress()"
        (input)="show(+$any($event.target).value)"
      />
    </div>
    <div class="sentence" [attr.aria-live]="playing() ? 'off' : 'polite'">
      <p class="progress">{{ progress() }}</p>
      @if (words(); as words) {
        <h2>{{ words.title }}</h2>
        <p>{{ words.body }}</p>
      }
    </div>`,
  styleUrl: './walkthrough-player.css',
})
export class WalkthroughPlayer {
  private readonly hintText = inject(HintText);
  private readonly window = inject(DOCUMENT).defaultView;

  readonly puzzle = input.required<Loaded>();

  protected readonly speeds = [0.5, 1, 2];
  protected readonly speed = signal(1);
  protected readonly total = computed(() => this.puzzle().walkthrough.steps.length);
  /** How many hints have been filled in; `total` is the solved board. */
  protected readonly step = linkedSignal({ source: this.puzzle, computation: () => 0 });
  /** It starts by itself, unless the device asks for reduced motion. */
  protected readonly playing = linkedSignal({
    source: this.puzzle,
    computation: () => !this.window?.matchMedia?.('(prefers-reduced-motion: reduce)').matches,
  });

  protected readonly progress = computed(() => {
    const step = this.step() + 1;
    const total = this.total();
    return step > total
      ? $localize`:@@player.solved:Solved!`
      : $localize`:@@player.step:Step ${step}:step: of ${total}:total:`;
  });

  protected readonly view = computed(() => {
    const puzzle = this.puzzle();
    const { start, steps } = puzzle.walkthrough;
    const step = this.step();
    const board = step ? steps[step - 1].board : start;
    const hint = steps[step]?.hint;
    const cells = board as number[];
    switch (puzzle.kind) {
      case 'lightsout':
        return { hint, lights: cells };
      case 'mines':
        return { hint, mines: { ...puzzle.layout, ...(board as Walkthrough<'mines'>['start']) } };
      case 'bridges': {
        const hintEdge = (hint?.args['edge'] as number | undefined) ?? null;
        return { hint, bridges: { ...puzzle.layout, counts: cells, hintEdge } };
      }
      default: {
        const { kind, layout } = puzzle;
        const givens = 'givens' in layout ? layout.givens : [];
        const regions = 'regions' in layout ? layout.regions : [];
        return { hint, grid: { kind, size: layout.size, values: cells, givens, regions } };
      }
    }
  });

  protected readonly words = computed<HintWords | null>(() => {
    const hint = this.view().hint;
    if (!hint) return null;
    const words = this.hintText.words(hint);
    // The app's Lights Out sentence is about a hint's cost, which a walkthrough has none of.
    if (hint.technique !== null) return words;
    const row = Math.floor(hint.cell / 5) + 1;
    const column = (hint.cell % 5) + 1;
    return {
      title: words.title,
      body: $localize`:@@player.press:Press the light in row ${row}:row:, column ${column}:column:. It is part of a shortest way to finish from this board.`,
    };
  });

  constructor() {
    effect((onCleanup) => {
      if (!this.playing()) return;
      const step = this.step();
      if (step >= this.total()) {
        this.playing.set(false);
        return;
      }
      // Longer sentences stay longer.
      const wait = (1500 + (this.words()?.body.length ?? 0) * 40) / this.speed();
      const timer = setTimeout(() => this.step.set(step + 1), wait);
      onCleanup(() => clearTimeout(timer));
    });
  }

  /** A step picked by hand stops the playing. */
  protected show(step: number): void {
    this.playing.set(false);
    this.step.set(step);
  }

  protected toggle(): void {
    if (!this.playing() && this.step() === this.total()) this.step.set(0);
    this.playing.update((playing) => !playing);
  }
}
