// The Sudoku, Takuzu and Crowns board, after lib/ui/grid_board.dart. The solvers also enter
// Bridges islands and Mines numbers on it.
import { Component, computed, input, linkedSignal, output } from '@angular/core';
import { Board, TOUCH_SLOP, position, spoken } from './board';

export interface CellChange {
  cell: number;
  value: number;
  /** Crowns: the cell's "no crown" cross, after the change. */
  cross?: boolean;
  /** Part of the same swipe as the change before it, so one undo takes both. */
  join?: boolean;
}

interface Swipe {
  pointer: number;
  x: number;
  y: number;
  /** The cell it started in, until it has moved far enough to be a swipe. */
  from: number | null;
  /** What it does: paints crosses or erases them. */
  cross: boolean;
  done: Set<number>;
}

@Component({
  selector: 'app-grid-board',
  template: `<div
      class="grid"
      role="group"
      [attr.aria-label]="name()"
      [class]="kind()"
      [class.interactive]="interactive()"
      [style.--size]="size()"
      [style.aspect-ratio]="size() + ' / ' + values().length / size()"
      (pointerdown)="down($event)"
      (pointermove)="move($event)"
      (pointerup)="up($event)"
      (pointercancel)="up($event)"
    >
      @for (cell of cells(); track cell.index) {
        <button
          type="button"
          [class]="cell.classes"
          [style.--fill]="cell.fill"
          [attr.aria-label]="cell.label"
          [attr.aria-current]="cell.selected || null"
          [attr.aria-disabled]="!interactive() || null"
          [tabindex]="interactive() && cell.index === current() ? 0 : -1"
          (click)="tap(cell.index, $event)"
          (focus)="select(cell.index)"
          (keydown)="key($event, cell.index)"
        >
          @if (cell.value && kind() === 'crowns') {
            <svg viewBox="0 0 100 100" aria-hidden="true">
              <path d="M10 80L4 28L30 50L50 16L70 50L96 28L90 80Z" />
              <rect x="10" y="86" width="80" height="9" rx="3" />
            </svg>
          } @else if (cell.value) {
            {{ cell.value - offset() }}
          } @else if (cell.cross) {
            <svg viewBox="0 0 100 100" aria-hidden="true">
              <path class="cross" d="M18 18L82 82M82 18L18 82" />
            </svg>
          }
          @if (cell.letter) {
            <span class="letter" aria-hidden="true">{{ cell.letter }}</span>
          }
        </button>
      }
    </div>
    @if (interactive() && keys().length) {
      <div class="keys">
        @for (key of keys(); track key.value) {
          <button type="button" [attr.aria-label]="key.label" (click)="enter(key.value)">
            {{ key.value ? key.value - offset() : '⌫' }}
          </button>
        }
      </div>
    }`,
  styleUrl: './grid-board.css',
})
export class GridBoard extends Board {
  readonly kind = input.required<'sudoku' | 'takuzu' | 'crowns' | 'islands' | 'numbers'>();
  /** Cells a row; only `numbers` may have another count of rows. */
  readonly size = input.required<number>();
  /**
   * The board now: 0 is empty; Takuzu's 0 and 1 are 1 and 2, a crown is 1, an island its number
   * and a Mines number one more than it shows.
   */
  readonly values = input.required<readonly number[]>();
  /** Cells that are not zero here are fixed. */
  readonly givens = input<readonly number[]>([]);
  readonly regions = input<readonly number[]>([]);
  readonly crosses = input<readonly number[]>([]);
  /** Cells that break a rule. */
  readonly wrong = input<readonly number[]>([]);
  /**
   * Crowns, to enter a puzzle: the region that taps, swipes and the letter keys paint. A change
   * then has the region as its value. A cell of `regions` that is -1 has none yet.
   */
  readonly paint = input<number | null>(null);
  readonly cellChange = output<CellChange>();
  /** The cell the player has gone to. */
  readonly cellSelect = output<number>();

  /** A hint's target becomes the selected cell, as in the app; taps and keys then move it. */
  protected override readonly current = linkedSignal<number | null, number>({
    source: this.target,
    computation: (target, previous) => target ?? previous?.value ?? 0,
  });

  private swipe: Swipe | null = null;
  private swiped = false;

  protected readonly name = computed(
    () =>
      ({
        sudoku: $localize`:@@puzzle.sudoku.name:Sudoku`,
        takuzu: $localize`:@@puzzle.takuzu.name:Takuzu`,
        crowns: $localize`:@@puzzle.crowns.name:Crowns`,
        islands: $localize`:@@puzzle.bridges.name:Bridges`,
        numbers: $localize`:@@puzzle.mines.name:Mines`,
      })[this.kind()],
  );

  /** How much more a value is than the number it shows. */
  protected readonly offset = computed(() =>
    this.kind() === 'takuzu' || this.kind() === 'numbers' ? 1 : 0,
  );

  /** The values the keys below the board enter, and 0 to erase. */
  protected readonly keys = computed(() => {
    const most = { sudoku: 9, takuzu: 0, crowns: 0, islands: 8, numbers: 9 }[this.kind()];
    if (!most) return [];
    return [...Array.from({ length: most }, (_, i) => i + 1), 0].map((value) => ({
      value,
      label: value
        ? $localize`:@@key.enter:Enter ${value - this.offset()}:symbol:`
        : $localize`:@@key.erase:Erase`,
    }));
  });

  protected readonly cells = computed(() => {
    const size = this.size();
    const regions = this.kind() === 'crowns' ? this.regions() : [];
    const sudoku = this.kind() === 'sudoku';
    return this.values().map((value, index) => {
      const row = Math.floor(index / size);
      const column = index % size;
      const region: number | undefined = regions[index] < 0 ? undefined : regions[index];
      const letter = region === undefined ? '' : String.fromCharCode(65 + region);
      const wrong = this.wrong().includes(index);
      const given = !!this.givens()[index];
      const cross = !value && this.crosses().includes(index);
      const selected = index === (this.interactive() ? this.current() : (this.target() ?? -1));
      const classes = [
        given ? 'given' : '',
        this.highlight(index) ?? '',
        selected ? 'selected' : '',
        wrong ? 'wrong' : '',
        (!regions.length ? sudoku && column % 3 === 2 : regions[index + 1] !== regions[index]) &&
        column < size - 1
          ? 'right'
          : '',
        (!regions.length ? sudoku && row % 3 === 2 : regions[index + size] !== regions[index]) &&
        row < size - 1
          ? 'bottom'
          : '',
      ].join(' ');
      const content = !value
        ? $localize`:@@cell.empty:empty`
        : this.kind() === 'crowns'
          ? $localize`:@@cell.crown:Crown`
          : String(value - this.offset());
      const label = spoken(
        position(row + 1, column + 1),
        content,
        given && $localize`:@@cell.given:given`,
        wrong && $localize`:@@cell.mistake:mistake`,
        !!letter && $localize`:@@cell.region:region ${letter}:region:`,
        this.hintWords(index),
        cross && $localize`:@@cell.noCrown:no crown`,
      );
      return {
        index,
        value,
        cross,
        selected,
        classes,
        label,
        fill: !regions.length
          ? null
          : region === undefined
            ? 'var(--surface)'
            : `var(--region-fill-${region % 8})`,
        letter: regions.indexOf(region!) === index ? letter : '',
      };
    });
  });

  /** One step: empty, then for Crowns a cross, then each symbol, and empty again. */
  protected tap(cell: number, event: MouseEvent): void {
    // The click that ends a swipe is not a tap; a key's click has no detail.
    if (!this.interactive() || (this.swiped && event.detail)) return;
    this.select(cell);
    const kind = this.kind();
    const paint = this.paint();
    if (paint !== null) {
      this.cellChange.emit({ cell, value: paint });
      return;
    }
    if (this.keys().length || this.givens()[cell]) return;
    const value = this.values()[cell];
    if (kind === 'takuzu') {
      this.cellChange.emit({ cell, value: (value + 1) % 3 });
    } else if (value) {
      this.cellChange.emit({ cell, value: 0, cross: false });
    } else {
      const crossed = this.crosses().includes(cell);
      this.cellChange.emit({ cell, value: crossed ? 1 : 0, cross: !crossed });
    }
  }

  protected select(cell: number): void {
    this.current.set(cell);
    if (this.interactive()) this.cellSelect.emit(cell);
  }

  protected enter(value: number): void {
    const cell = this.current();
    if (!this.givens()[cell] && this.values()[cell] !== value) {
      this.cellChange.emit({ cell, value });
    }
  }

  protected key(event: KeyboardEvent, cell: number): void {
    if (!this.interactive() || event.ctrlKey || event.metaKey || event.altKey) return;
    const typed = this.typed(event.key);
    if (typed !== null) {
      event.preventDefault();
      this.current.set(cell);
      this.enter(typed);
    } else if (this.paint() !== null && /^[a-h]$/i.test(event.key)) {
      const region = event.key.toLowerCase().charCodeAt(0) - 97;
      if (region < this.size()) this.cellChange.emit({ cell, value: region });
    } else {
      this.arrows(event, cell, this.size());
    }
  }

  /** The value a key enters, if it is one of this board's. */
  private typed(key: string): number | null {
    const keys = this.keys();
    if (!keys.length) return null;
    // 0 erases, except where it is a number of its own.
    if (key === 'Backspace' || key === 'Delete' || (key === '0' && !this.offset())) return 0;
    if (!/^[0-9]$/.test(key)) return null;
    const value = Number(key) + this.offset();
    return keys.some((option) => option.value === value) ? value : null;
  }

  private cellAt(grid: HTMLElement, x: number, y: number): number | null {
    const box = grid.getBoundingClientRect();
    const size = this.size();
    const column = Math.floor(((x - box.left) * size) / box.width);
    const row = Math.floor(((y - box.top) * size) / box.height);
    return column >= 0 && column < size && row >= 0 && row < size ? row * size + column : null;
  }

  protected down(event: PointerEvent): void {
    // One finger at a time, or the line would jump between two.
    if (this.swipe || event.button !== 0) return;
    this.swiped = false;
    if (!this.interactive() || this.kind() !== 'crowns') return;
    const { pointerId: pointer, clientX: x, clientY: y } = event;
    const from = this.cellAt(event.currentTarget as HTMLElement, x, y);
    this.swipe = { pointer, x, y, from, cross: true, done: new Set() };
  }

  protected move(event: PointerEvent): void {
    const swipe = this.swipe;
    if (!swipe || swipe.pointer !== event.pointerId) return;
    // A mouse let go outside, before the board captured it, sends no pointerup.
    if (!(event.buttons & 1)) {
      this.swipe = null;
      return;
    }
    const grid = event.currentTarget as HTMLElement;
    const { clientX: x, clientY: y } = event;
    const distance = Math.hypot(x - swipe.x, y - swipe.y);
    const from = swipe.from;
    if (!this.swiped) {
      if (distance <= TOUCH_SLOP) return;
      this.swiped = true;
      // Crosses only start from an empty cell or a cross; paint from any.
      if (
        from === null ||
        (this.paint() === null && (this.givens()[from] || this.values()[from]))
      ) {
        this.swipe = null;
        return;
      }
      grid.setPointerCapture?.(swipe.pointer);
      swipe.cross = !this.crosses().includes(from);
      this.stroke(swipe, from);
    }
    // In short steps, so that a fast finger skips no cell.
    const step = grid.getBoundingClientRect().width / this.size() / 8;
    const steps = Math.ceil(distance / step);
    for (let i = 1; i <= steps; i++) {
      const at = i / steps;
      const cell = this.cellAt(grid, swipe.x + (x - swipe.x) * at, swipe.y + (y - swipe.y) * at);
      if (cell !== null) this.stroke(swipe, cell);
    }
    swipe.x = x;
    swipe.y = y;
  }

  protected up(event: PointerEvent): void {
    if (this.swipe?.pointer === event.pointerId) this.swipe = null;
  }

  private stroke(swipe: Swipe, cell: number): void {
    const region = this.paint();
    if (region !== null) {
      if (!swipe.done.has(cell)) this.cellChange.emit({ cell, value: region });
      swipe.done.add(cell);
      return;
    }
    if (
      swipe.done.has(cell) ||
      this.givens()[cell] ||
      this.values()[cell] ||
      this.crosses().includes(cell) === swipe.cross
    ) {
      return;
    }
    const join = swipe.done.size > 0;
    swipe.done.add(cell);
    this.cellChange.emit({ cell, value: 0, cross: swipe.cross, join });
  }
}
