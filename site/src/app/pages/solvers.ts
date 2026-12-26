// Takes a puzzle the user types in on one of the boards, and asks the engine to solve it.
import {
  Component,
  DestroyRef,
  computed,
  effect,
  inject,
  linkedSignal,
  signal,
} from '@angular/core';
import { ActivatedRoute } from '@angular/router';
import { BridgesBoard } from '../boards/bridges-board';
import { CellChange, GridBoard } from '../boards/grid-board';
import { LightsOutBoard } from '../boards/lights-out-board';
import { MinesBoard } from '../boards/mines-board';
import { AnyKind, Engine, Forced, Inputs, Solved } from '../engine';

/** As in the app: how long an entry stands before it is marked. */
export const SETTLE_AFTER = 2500;

type Entry = { [K in AnyKind]: { kind: K; input: Inputs[K] } }[AnyKind];

/** A range of whole numbers, both ends in it. */
const range = (from: number, to: number) =>
  Array.from({ length: to - from + 1 }, (_, i) => from + i);

/** The sizes of each kind, and the one it starts with. */
const SIZES: Record<AnyKind, { all: number[]; first: number }> = {
  lightsout: { all: [5], first: 5 },
  sudoku: { all: [9], first: 9 },
  takuzu: { all: [6, 8, 10], first: 6 },
  crowns: { all: [6, 7, 8], first: 6 },
  bridges: { all: range(2, 10), first: 7 },
  // The width; the height is picked beside it.
  mines: { all: range(1, 16), first: 8 },
};

@Component({
  selector: 'app-solvers',
  imports: [BridgesBoard, GridBoard, LightsOutBoard, MinesBoard],
  template: `<h1 i18n="@@solvers.heading">Solvers</h1>
    <form (submit)="$event.preventDefault()">
      <label>
        <ng-container i18n="@@picker.puzzle">Puzzle</ng-container>
        <select name="puzzle" (change)="kind.set($any($event.target).value)">
          @for (option of puzzles; track option.id) {
            <option [value]="option.id" [selected]="option.id === kind()">{{ option.name }}</option>
          }
        </select>
      </label>
      @if (kind() === 'mines') {
        <label>
          <ng-container i18n="@@solvers.width">Width</ng-container>
          <select name="size" (change)="size.set(+$any($event.target).value)">
            @for (option of sizes(); track option) {
              <option [value]="option" [selected]="option === size()">{{ option }}</option>
            }
          </select>
        </label>
        <label>
          <ng-container i18n="@@solvers.height">Height</ng-container>
          <select name="height" (change)="height.set(+$any($event.target).value)">
            @for (option of sizes(); track option) {
              <option [value]="option" [selected]="option === height()">{{ option }}</option>
            }
          </select>
        </label>
        <label>
          <ng-container i18n="@@solvers.mines">Mines</ng-container>
          <input
            type="number"
            name="mines"
            min="0"
            [max]="size() * height()"
            [value]="mines()"
            (input)="mines.set($any($event.target).valueAsNumber)"
          />
        </label>
      } @else if (sizes().length > 1) {
        <label>
          <ng-container i18n="@@solvers.size">Size</ng-container>
          <select name="size" (change)="size.set(+$any($event.target).value)">
            @for (option of sizes(); track option) {
              <option [value]="option" [selected]="option === size()">
                {{ option }} × {{ option }}
              </option>
            }
          </select>
        </label>
      }
    </form>
    <p>{{ help() }}</p>
    @if (kind() === 'crowns') {
      <div
        class="palette"
        role="group"
        aria-label="Region to paint"
        i18n-aria-label="@@solvers.palette"
      >
        @for (option of regions(); track option.region) {
          <button
            type="button"
            [style.background]="option.fill"
            [attr.aria-label]="option.label"
            [attr.aria-pressed]="option.region === region()"
            (click)="region.set(option.region)"
          >
            {{ option.letter }}
          </button>
        }
      </div>
    }
    @for (board of [key()]; track board) {
      @if (kind(); as kind) {
        @if (kind === 'lightsout') {
          <app-lights-out-board interactive [values]="cells()" (press)="toggle($event)" />
        } @else {
          <app-grid-board
            interactive
            [kind]="kind === 'bridges' ? 'islands' : kind === 'mines' ? 'numbers' : kind"
            [size]="size()"
            [values]="kind === 'crowns' ? none() : cells()"
            [regions]="kind === 'crowns' ? cells() : []"
            [paint]="kind === 'crowns' ? region() : null"
            [wrong]="marked()"
            (cellChange)="change($event)"
            (cellSelect)="select($event)"
          />
        }
      }
    }
    <div class="actions">
      <button type="button" class="solve" [disabled]="!entry() || busy()" (click)="solve()">
        <ng-container i18n="@@solvers.solve">Solve</ng-container>
      </button>
      <button type="button" (click)="clear()">
        <ng-container i18n="@@solvers.clear">Clear</ng-container>
      </button>
    </div>
    <div role="status">
      <p>{{ message() }}</p>
    </div>
    @if (answer(); as answer) {
      <h2 i18n="@@solvers.solution">Solution</h2>
      @if (answer.kind === 'lightsout') {
        <app-lights-out-board [values]="cells()" [presses]="answer.presses" />
      } @else if (answer.kind === 'bridges') {
        <app-bridges-board
          [size]="size()"
          [islands]="answer.islands"
          [numbers]="answer.numbers"
          [edges]="answer.edges"
          [crossing]="answer.crossing"
          [bridges]="answer.counts"
        />
      } @else if (answer.kind === 'mines') {
        <app-mines-board
          [width]="size()"
          [mines]="mines()"
          [view]="answer.view"
          [safe]="answer.forced.safe"
          [mined]="answer.forced.mines"
        />
      } @else {
        <app-grid-board
          [kind]="answer.kind"
          [size]="size()"
          [values]="answer.values"
          [givens]="answer.kind === 'crowns' ? [] : cells()"
          [regions]="answer.kind === 'crowns' ? cells() : []"
        />
      }
    }`,
  styles: `
    form,
    .actions,
    .palette {
      display: flex;
      flex-wrap: wrap;
      gap: 0.5rem 1rem;
      margin: 1rem 0;
    }
    label {
      display: grid;
    }
    select,
    input,
    button {
      min-width: 3rem;
      min-height: 3rem;
      padding: 0 0.75rem;
      border: 1px solid var(--outline);
      border-radius: 8px;
      background: var(--surface);
      color: var(--on-surface);
      font: inherit;
      cursor: pointer;
    }
    button:disabled {
      opacity: 0.5;
      cursor: default;
    }
    .solve {
      background: var(--secondary-container);
      color: var(--on-secondary-container);
      font-weight: 800;
    }
    .palette button {
      color: var(--region-ink);
      font-weight: 800;
    }
    .palette [aria-pressed='true'] {
      box-shadow: inset 0 0 0 3px var(--primary);
    }
  `,
})
export class Solvers {
  private readonly engine = inject(Engine);

  // In the order of the home page.
  protected readonly puzzles: { id: AnyKind; name: string }[] = [
    { id: 'lightsout', name: $localize`:@@puzzle.lightsOut.name:Lights Out` },
    { id: 'sudoku', name: $localize`:@@puzzle.sudoku.name:Sudoku` },
    { id: 'takuzu', name: $localize`:@@puzzle.takuzu.name:Takuzu` },
    { id: 'crowns', name: $localize`:@@puzzle.crowns.name:Crowns` },
    { id: 'bridges', name: $localize`:@@puzzle.bridges.name:Bridges` },
    { id: 'mines', name: $localize`:@@puzzle.mines.name:Mines` },
  ];

  /** A link, such as a guide's, may name the puzzle to start with. */
  private readonly asked = inject(ActivatedRoute, { optional: true })?.snapshot.queryParamMap.get(
    'puzzle',
  );
  protected readonly kind = signal<AnyKind>(
    this.puzzles.find((option) => option.id === this.asked)?.id ?? 'lightsout',
  );
  protected readonly sizes = computed(() => SIZES[this.kind()].all);
  protected readonly size = linkedSignal(() => SIZES[this.kind()].first);
  /** Mines: the rows, and the mines in all. */
  protected readonly height = signal(8);
  protected readonly mines = signal(10);
  private readonly rows = computed(() => (this.kind() === 'mines' ? this.height() : this.size()));
  /** Changes when the board is another one, which starts everything over. */
  protected readonly key = computed(() => `${this.kind()} ${this.size()} ${this.rows()}`);
  /**
   * What has been typed in: Crowns has each cell's region, or -1; the others their board's values,
   * 0 for empty.
   */
  protected readonly cells = linkedSignal({
    source: this.key,
    computation: () =>
      Array<number>(this.size() * this.rows()).fill(this.kind() === 'crowns' ? -1 : 0),
  });
  protected readonly none = computed(() => Array<number>(this.size() ** 2).fill(0));
  /** The region being painted. */
  protected readonly region = linkedSignal({ source: this.key, computation: () => 0 });
  protected readonly regions = computed(() =>
    Array.from({ length: this.size() }, (_, region) => {
      const letter = String.fromCharCode(65 + region);
      return {
        region,
        letter,
        fill: `var(--region-fill-${region})`,
        label: $localize`:@@cell.region:region ${letter}:region:`,
      };
    }),
  );

  /** What the engine is asked; null while the entry is not complete. */
  protected readonly entry = computed<Entry | null>(() => this.entryOf(this.cells()));

  /** The cell just changed, whose marks wait, as in lib/core/grid_rules.dart. */
  private readonly fresh = linkedSignal<string, number | null>({
    source: this.key,
    computation: () => null,
  });
  private timer?: ReturnType<typeof setTimeout>;
  /** What may be marked: the entry without the cell just changed. */
  private readonly markable = computed(() => {
    const fresh = this.fresh();
    // Only these have rules an entry can break.
    if (!['sudoku', 'takuzu', 'mines'].includes(this.kind())) return null;
    const cells = this.cells().map((value, cell) => (cell === fresh ? 0 : value));
    // No Mines mark depends on the total without flags, so one that always fits stands in.
    return this.entryOf(cells, cells.length);
  });
  private readonly wrong = linkedSignal<string, number[]>({
    source: this.key,
    computation: () => [],
  });
  protected readonly marked = computed(() => this.wrong().filter((cell) => cell !== this.fresh()));

  // Both start over with every edit, so that an answer to an older entry is never shown.
  private readonly result = linkedSignal<Entry | null, Solved | 'failed' | null>({
    source: this.entry,
    computation: () => null,
  });
  protected readonly busy = linkedSignal({ source: this.entry, computation: () => false });

  protected readonly help = computed(
    () =>
      ({
        lightsout: $localize`:@@solvers.help.lightsOut:Tap a light to switch only that one on or off, until the board is the one to solve.`,
        sudoku: $localize`:@@solvers.help.sudoku:Tap a cell, then a digit, or type the digits.`,
        takuzu: $localize`:@@solvers.help.takuzu:Tap a cell to change it: empty, 0, 1 and empty again.`,
        bridges: $localize`:@@solvers.help.bridges:Tap a cell, then the number of the island there, from 1 to 8.`,
        mines: $localize`:@@solvers.help.mines:Tap an open cell, then the number it shows. Leave covered cells empty, and set how many mines there are in all.`,
        crowns: $localize`:@@solvers.help.crowns:Pick a region, then tap or swipe over its cells, or type its letter. Every cell needs a region, and every region at least one cell.`,
      })[this.kind()],
  );

  protected readonly message = computed(() => {
    const result = this.result();
    if (this.busy()) return $localize`:@@solvers.busy:Solving…`;
    if (result === null) {
      if (this.entry()) return '';
      return {
        crowns: $localize`:@@solvers.unpainted:Paint every cell first.`,
        bridges: $localize`:@@solvers.noIslands:Enter at least one island first.`,
        mines: $localize`:@@solvers.noMines:Set the number of mines, from 0 to the number of cells.`,
        lightsout: '',
        sudoku: '',
        takuzu: '',
      }[this.kind()];
    }
    if (result === 'failed') return $localize`:@@solvers.failed:The puzzle could not be solved.`;
    const lights = this.kind() === 'lightsout';
    if (this.kind() === 'mines' && result.solution) {
      const { safe, mines, guess } = result.solution as Forced;
      const counts = $localize`:@@solvers.forced:Certainly safe: ${safe.length}:safe:. Certainly mines: ${mines.length}:mines:.`;
      if (result.status === 'unique') {
        return $localize`:@@solvers.allForced:${counts}:counts: Every covered cell is decided.`;
      }
      return guess
        ? $localize`:@@solvers.guess:${counts}:counts: No covered cell is certainly safe, so opening one is a guess.`
        : $localize`:@@solvers.someForced:${counts}:counts: The other covered cells are not decided yet.`;
    }
    switch (result.status) {
      case 'unique':
        if (!lights) return $localize`:@@solvers.unique:This puzzle has exactly one solution.`;
        return (result.solution as number[]).includes(1)
          ? $localize`:@@solvers.lightsSolvable:Solvable. Press the ringed lights, in any order: that is a shortest way to turn every light off.`
          : $localize`:@@solvers.lightsOff:Every light is already off: there is nothing to press.`;
      case 'multiple':
        return $localize`:@@solvers.multiple:This puzzle has more than one solution. One of them is shown.`;
      case 'none':
        if (this.kind() === 'mines') {
          return $localize`:@@solvers.minesNone:No way of placing the mines fits these numbers and this total.`;
        }
        return lights
          ? $localize`:@@solvers.lightsNone:This board cannot be solved: no presses turn every light off.`
          : $localize`:@@solvers.none:This puzzle has no solution.`;
      case 'invalid':
        return this.kind() === 'crowns'
          ? $localize`:@@solvers.invalidCrowns:This is not a puzzle: every region needs at least one cell.`
          : $localize`:@@solvers.invalid:This is not a valid puzzle: it breaks a rule as entered.`;
      case 'gaveUp':
        return $localize`:@@solvers.gaveUp:The solver gave up, so it is not known whether this puzzle has a solution. Entering more of it may help.`;
    }
  });

  /** The board that answers the entry, if the engine found one. */
  protected readonly answer = computed(() => {
    const result = this.result();
    if (!result || result === 'failed' || !result.solution) return null;
    const kind = this.kind();
    const solution = result.solution as number[];
    const entry = this.entry();
    if (entry?.kind === 'mines') {
      return { kind: entry.kind, view: entry.input.view, forced: result.solution as Forced };
    }
    if (entry?.kind === 'bridges') {
      const { islands, numbers } = entry.input;
      const { edges = [], crossing = [] } = result;
      return { kind: entry.kind, islands, numbers, edges, crossing, counts: solution };
    }
    return kind === 'lightsout'
      ? { kind, presses: solution.flatMap((value, cell) => (value ? [cell] : [])) }
      : { kind: kind as 'sudoku' | 'takuzu' | 'crowns', values: solution };
  });

  constructor() {
    inject(DestroyRef).onDestroy(() => clearTimeout(this.timer));
    effect(() => {
      const asked = this.markable();
      if (!asked) return;
      this.engine.conflicts(asked.kind, asked.input).then(
        (cells) => {
          if (this.markable() === asked) this.wrong.set(cells);
        },
        // Unmarked; Solve says what is wrong with the engine.
        () => undefined,
      );
    });
  }

  private entryOf(cells: number[], total?: number): Entry | null {
    const kind = this.kind();
    const size = this.size();
    switch (kind) {
      case 'lightsout':
        return { kind, input: { board: cells } };
      case 'sudoku':
        return { kind, input: { givens: cells } };
      case 'takuzu':
        return { kind, input: { size, givens: cells } };
      case 'crowns':
        return cells.includes(-1) ? null : { kind, input: { size, regions: cells } };
      case 'bridges': {
        const islands = cells.flatMap((value, cell) => (value ? [cell] : []));
        const numbers = islands.map((cell) => cells[cell]);
        return islands.length ? { kind, input: { size, islands, numbers } } : null;
      }
      case 'mines': {
        const mines = total ?? this.mines();
        if (!Number.isInteger(mines) || mines < 0 || mines > cells.length) return null;
        const view = cells.map((value) => value - 1);
        return { kind, input: { width: size, height: this.height(), mines, view } };
      }
    }
  }

  private set(cell: number, value: number): void {
    if (this.cells()[cell] === value) return;
    this.cells.update((cells) => cells.map((old, at) => (at === cell ? value : old)));
  }

  protected toggle(cell: number): void {
    this.set(cell, 1 - this.cells()[cell]);
  }

  protected change({ cell, value }: CellChange): void {
    if (this.kind() === 'crowns') {
      // A letter key paints another region than the picked one.
      this.region.set(value);
    } else {
      this.fresh.set(cell);
      clearTimeout(this.timer);
      this.timer = setTimeout(() => this.fresh.set(null), SETTLE_AFTER);
    }
    this.set(cell, value);
  }

  /** Going to another cell leaves the last entry to stand. */
  protected select(cell: number): void {
    if (cell !== this.fresh()) this.fresh.set(null);
  }

  protected clear(): void {
    this.fresh.set(null);
    this.cells.set(this.cells().map(() => (this.kind() === 'crowns' ? -1 : 0)));
  }

  protected async solve(): Promise<void> {
    const asked = this.entry();
    if (!asked) return;
    this.fresh.set(null);
    this.busy.set(true);
    const result = await this.engine.solve(asked.kind, asked.input).catch(() => 'failed' as const);
    if (this.entry() !== asked) return;
    this.busy.set(false);
    this.result.set(result);
  }
}
