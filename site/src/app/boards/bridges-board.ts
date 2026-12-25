// The Bridges board, after lib/ui/bridges_view.dart. It is drawn with 100 units to a cell.
import { Component, computed, input } from '@angular/core';
import { Board, spoken } from './board';

@Component({
  selector: 'app-bridges-board',
  template: `<div class="sea" role="group" [attr.aria-label]="name">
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
        tabindex="-1"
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
  </div>`,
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
  /** The bridges on each edge. */
  readonly bridges = input.required<readonly number[]>();
  /** The bridges a hint has locked on each edge. */
  readonly floors = input<readonly number[]>([]);
  /** The line a hint is about. */
  readonly hintEdge = input<number | null>(null);
  protected readonly name = $localize`:@@puzzle.bridges.name:Bridges`;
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
}
