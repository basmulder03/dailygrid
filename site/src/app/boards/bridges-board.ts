// The Bridges board, after lib/ui/bridges_view.dart. It is drawn with 100 units to a cell.
import { Component, computed, input, output } from '@angular/core';
import { Board, TOUCH_SLOP, spoken } from './board';

export interface BridgeChange {
  edge: number;
  /** The bridges on it after the change. */
  count: number;
}

interface Point {
  x: number;
  y: number;
}

interface Press extends Point {
  pointer: number;
  /** The island it started on, from which it may drag. */
  island: number | null;
}

@Component({
  selector: 'app-bridges-board',
  template: `<div
      class="sea"
      role="group"
      [attr.aria-label]="name"
      [class.interactive]="interactive()"
      (pointerdown)="down($event)"
      (pointermove)="move($event)"
      (pointerup)="up($event)"
      (pointercancel)="cancel($event)"
      (click)="tap($event)"
      (keydown)="key($event)"
    >
      <svg [attr.viewBox]="viewBox()" aria-hidden="true">
        @for (line of lines(); track line.edge) {
          @for (path of line.paths; track $index) {
            <path class="bridge" [attr.d]="path" />
          }
          @if (line.knot; as knot) {
            <rect class="knot" [attr.x]="knot.x - 10" [attr.y]="knot.y - 10" />
          }
          @for (path of line.hint; track $index) {
            <path class="hint" [attr.d]="path" />
          }
        }
        @for (island of spots(); track island.index) {
          <g [class]="island.classes">
            <circle [attr.cx]="island.x" [attr.cy]="island.y" r="42" />
            <text [attr.x]="island.x" [attr.y]="island.y">{{ island.number }}</text>
          </g>
        }
      </svg>
      @for (line of lines(); track line.edge) {
        <button
          type="button"
          [style.left.%]="line.middle.x / size()"
          [style.top.%]="line.middle.y / size()"
          [style.width.%]="80 / size()"
          [attr.aria-label]="line.label"
          [attr.aria-disabled]="!interactive() || null"
          [tabindex]="interactive() && line.edge === current() ? 0 : -1"
          (click)="activate(line.edge, $event)"
          (focus)="current.set(line.edge)"
        ></button>
      }
      @for (island of spots(); track island.index) {
        <span
          class="island"
          role="img"
          [style.left.%]="island.x / size()"
          [style.top.%]="island.y / size()"
          [style.width.%]="100 / size()"
          [attr.aria-label]="island.label"
        ></span>
      }
    </div>
    @if (interactive()) {
      <p>{{ prompt }}</p>
    }`,
  styleUrl: './bridges-board.css',
})
export class BridgesBoard extends Board {
  /** Cells a side. */
  readonly size = input.required<number>();
  /** The cell of each island, and its number. */
  readonly islands = input.required<readonly number[]>();
  readonly numbers = input.required<readonly number[]>();
  /** The pairs of islands a line could join: left to right, or top to bottom. */
  readonly edges = input.required<readonly (readonly [number, number])[]>();
  /** For each edge, the edges that cross it. */
  readonly crossing = input.required<readonly (readonly number[])[]>();
  /** The bridges on each edge. */
  readonly bridges = input.required<readonly number[]>();
  /** The bridges a hint has locked on each edge. */
  readonly floors = input<readonly number[]>([]);
  /** The line a hint is about. */
  readonly hintEdge = input<number | null>(null);
  readonly bridgeChange = output<BridgeChange>();

  protected readonly name = $localize`:@@puzzle.bridges.name:Bridges`;
  protected readonly prompt = $localize`:@@bridges.tapPrompt:Tap between islands, or drag from one.`;

  private press: Press | null = null;
  /** The last press started on an island or moved: its click is not a tap. */
  private spent = false;

  protected readonly viewBox = computed(() => `0 0 ${this.size() * 100} ${this.size() * 100}`);

  private readonly centres = computed(() => {
    const size = this.size();
    return this.islands().map((cell) => ({
      x: ((cell % size) + 0.5) * 100,
      y: (Math.floor(cell / size) + 0.5) * 100,
    }));
  });

  protected readonly spots = computed(() =>
    this.centres().map(({ x, y }, index) => {
      const number = this.numbers()[index];
      const count = this.edges().reduce(
        (sum, ends, edge) => sum + (ends.includes(index) ? this.bridges()[edge] : 0),
        0,
      );
      // As in the app, an island has no target look: the hint is about a line.
      const highlight = this.highlight(index);
      const label = spoken(
        $localize`:@@bridges.islandAt:Island at row ${Math.floor(y / 100) + 1}:row:, column ${Math.floor(x / 100) + 1}:column:`,
        $localize`:@@bridges.islandNumber:number ${number}:number:`,
        $localize`:@@bridges.count:bridges ${count}:count:`,
        highlight === 'evidence' && $localize`:@@cell.hintEvidence:used by the hint`,
        highlight === 'focus' && $localize`:@@cell.hintFocus:looked at by the hint`,
      );
      return { index, x, y, number, classes: highlight ?? '', label };
    }),
  );

  protected readonly lines = computed(() => {
    const centres = this.centres();
    return this.edges().map(([a, b], edge) => {
      const from = centres[a];
      const to = centres[b];
      const across = from.y === to.y;
      const count = this.bridges()[edge];
      const floor = this.floors()[edge] ?? 0;
      const middle = { x: (from.x + to.x) / 2, y: (from.y + to.y) / 2 };
      // A line beside the straight one, `by` units off, cut short at both ends.
      const path = (by: number, cut = 0) =>
        across
          ? `M${from.x + cut} ${from.y + by}H${to.x - cut}`
          : `M${from.x + by} ${from.y + cut}V${to.y - cut}`;
      const label = spoken(
        $localize`:@@bridges.line:Line from row ${Math.floor(from.y / 100) + 1}:fromRow:, column ${Math.floor(from.x / 100) + 1}:fromColumn: to row ${Math.floor(to.y / 100) + 1}:toRow:, column ${Math.floor(to.x / 100) + 1}:toColumn:`,
        $localize`:@@bridges.count:bridges ${count}:count:`,
        floor > 0 && $localize`:@@cell.hintLocked:hint, locked`,
        this.hintEdge() === edge && $localize`:@@cell.hintTarget:hint target`,
      );
      return {
        edge,
        middle,
        label,
        paths: count === 1 ? [path(0)] : count === 2 ? [path(-12), path(12)] : [],
        knot: floor > 0 ? middle : null,
        hint: this.hintEdge() === edge ? [path(-26, 50), path(26, 50)] : [],
      };
    });
  });

  /** Whether a bridge that is there crosses the line `edge`. */
  private blocked(edge: number): boolean {
    return this.crossing()[edge].some((other) => this.bridges()[other] > 0);
  }

  private point(grid: EventTarget, event: MouseEvent): Point {
    const box = (grid as HTMLElement).getBoundingClientRect();
    const scale = (this.size() * 100) / box.width;
    return { x: (event.clientX - box.left) * scale, y: (event.clientY - box.top) * scale };
  }

  private islandAt({ x, y }: Point): number | null {
    const found = this.centres().findIndex((c) => Math.hypot(c.x - x, c.y - y) <= 50);
    return found < 0 ? null : found;
  }

  /** The line within half a cell. Where two cross, one that can be built wins, then the nearer. */
  private edgeAt({ x, y }: Point): number | null {
    let best: number | null = null;
    let bestScore = Infinity;
    this.edges().forEach(([a, b], edge) => {
      const from = this.centres()[a];
      const to = this.centres()[b];
      const across = from.y === to.y;
      const along = across ? x : y;
      const off = Math.abs(across ? y - from.y : x - from.x);
      if (along < (across ? from.x : from.y) || along > (across ? to.x : to.y) || off > 50) return;
      const score = off + (this.blocked(edge) ? 100 : 0);
      if (score < bestScore) {
        best = edge;
        bestScore = score;
      }
    });
    return best;
  }

  private change(edge: number, count: number): void {
    if (count > 0 && this.blocked(edge)) return;
    if (count !== this.bridges()[edge]) this.bridgeChange.emit({ edge, count });
  }

  /** One, two, then back to none, or to what a hint locked there. */
  private cycle(edge: number): void {
    const count = this.bridges()[edge];
    this.current.set(edge);
    this.change(edge, count >= 2 ? (this.floors()[edge] ?? 0) : count + 1);
  }

  /** A line's button takes no pointer, so this is a key or a screen reader. */
  protected activate(edge: number, event: Event): void {
    event.stopPropagation();
    if (this.interactive()) this.cycle(edge);
  }

  protected key(event: KeyboardEvent): void {
    const edge = this.current();
    const step = { ArrowLeft: -1, ArrowUp: -1, ArrowRight: 1, ArrowDown: 1 }[event.key];
    // With a modifier the key is the browser's, as in the grid boards.
    if (!this.interactive() || !step || event.ctrlKey || event.metaKey || event.altKey) return;
    event.preventDefault();
    const next = Math.min(Math.max(edge + step, 0), this.edges().length - 1);
    this.current.set(next);
    const buttons = (event.currentTarget as HTMLElement).querySelectorAll('button');
    buttons[next].focus();
  }

  protected tap(event: MouseEvent): void {
    if (!this.interactive() || (this.spent && event.detail)) return;
    const point = this.point(event.currentTarget!, event);
    if (this.islandAt(point) !== null) return;
    const edge = this.edgeAt(point);
    if (edge !== null) this.cycle(edge);
  }

  protected down(event: PointerEvent): void {
    // One finger at a time.
    if (this.press || event.button !== 0 || !this.interactive()) return;
    const grid = event.currentTarget as HTMLElement;
    const island = this.islandAt(this.point(grid, event));
    this.spent = island !== null;
    // So that a mouse that leaves the board still ends its drag here.
    if (island !== null) grid.setPointerCapture?.(event.pointerId);
    const { pointerId: pointer, clientX: x, clientY: y } = event;
    this.press = { pointer, x, y, island };
  }

  protected move(event: PointerEvent): void {
    const press = this.press;
    if (press?.pointer !== event.pointerId) return;
    // A mouse let go off the board sends it no pointerup.
    if (!(event.buttons & 1)) {
      this.press = null;
      return;
    }
    if (Math.hypot(event.clientX - press.x, event.clientY - press.y) > TOUCH_SLOP) {
      this.spent = true;
    }
  }

  protected cancel(event: PointerEvent): void {
    if (this.press?.pointer === event.pointerId) this.press = null;
  }

  /** A drag from an island adds a bridge towards where it went. */
  protected up(event: PointerEvent): void {
    const press = this.press;
    if (press?.pointer !== event.pointerId) return;
    this.press = null;
    const island = press.island;
    if (island === null) return;
    const grid = event.currentTarget as HTMLElement;
    const to = this.point(grid, event);
    const from = this.point(grid, { clientX: press.x, clientY: press.y } as MouseEvent);
    const way = { x: to.x - from.x, y: to.y - from.y };
    if (Math.max(Math.abs(way.x), Math.abs(way.y)) < 50) return;
    const across = Math.abs(way.x) > Math.abs(way.y);
    const centres = this.centres();
    const edge = this.edges().findIndex(([a, b]) => {
      if (a !== island && b !== island) return false;
      const other = centres[a === island ? b : a];
      const d = { x: other.x - centres[island].x, y: other.y - centres[island].y };
      return across ? d.y === 0 && d.x * way.x > 0 : d.x === 0 && d.y * way.y > 0;
    });
    if (edge >= 0 && this.bridges()[edge] < 2) this.change(edge, this.bridges()[edge] + 1);
  }
}
