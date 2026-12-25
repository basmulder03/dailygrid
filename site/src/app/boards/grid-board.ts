// The Sudoku, Takuzu and Crowns board, after lib/ui/grid_board.dart.
import { Component, computed, input } from '@angular/core';
import { Board, position, spoken } from './board';

@Component({
  selector: 'app-grid-board',
  template: `<div
    class="grid"
    role="group"
    [attr.aria-label]="name()"
    [class]="kind()"
    [style.--size]="size()"
  >
    @for (cell of cells(); track cell.index) {
      <button
        type="button"
        [class]="cell.classes"
        [style.--fill]="cell.fill"
        [attr.aria-label]="cell.label"
        [attr.aria-current]="cell.selected || null"
        tabindex="-1"
      >
        @if (cell.value && kind() === 'crowns') {
          <svg viewBox="0 0 100 100" aria-hidden="true">
            <path d="M10 80L4 28L30 50L50 16L70 50L96 28L90 80Z" />
            <rect x="10" y="86" width="80" height="9" rx="3" />
          </svg>
        } @else if (cell.value) {
          {{ kind() === 'takuzu' ? cell.value - 1 : cell.value }}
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
  </div>`,
  styleUrl: './grid-board.css',
})
export class GridBoard extends Board {
  readonly kind = input.required<'sudoku' | 'takuzu' | 'crowns'>();
  readonly size = input.required<number>();
  /** The board now: 0 is empty; Takuzu's 0 and 1 are 1 and 2, a crown is 1. */
  readonly values = input.required<readonly number[]>();
  /** Cells that are not zero here are fixed. */
  readonly givens = input<readonly number[]>([]);
  readonly regions = input<readonly number[]>([]);
  readonly crosses = input<readonly number[]>([]);

  protected readonly name = computed(
    () =>
      ({
        sudoku: $localize`:@@puzzle.sudoku.name:Sudoku`,
        takuzu: $localize`:@@puzzle.takuzu.name:Takuzu`,
        crowns: $localize`:@@puzzle.crowns.name:Crowns`,
      })[this.kind()],
  );

  protected readonly cells = computed(() => {
    const size = this.size();
    const regions = this.kind() === 'crowns' ? this.regions() : [];
    const sudoku = this.kind() === 'sudoku';
    return this.values().map((value, index) => {
      const row = Math.floor(index / size);
      const column = index % size;
      const region: number | undefined = regions[index];
      const letter = region === undefined ? '' : String.fromCharCode(65 + region);
      const given = !!this.givens()[index];
      const cross = !value && this.crosses().includes(index);
      // A hint's target is the selected cell, as in the app.
      const selected = index === this.target();
      const classes = [
        given ? 'given' : '',
        this.highlight(index) ?? '',
        selected ? 'selected' : '',
        (region === undefined ? sudoku && column % 3 === 2 : regions[index + 1] !== region) &&
        column < size - 1
          ? 'right'
          : '',
        (region === undefined ? sudoku && row % 3 === 2 : regions[index + size] !== region) &&
        row < size - 1
          ? 'bottom'
          : '',
      ].join(' ');
      const content = !value
        ? $localize`:@@cell.empty:empty`
        : this.kind() === 'crowns'
          ? $localize`:@@cell.crown:Crown`
          : String(this.kind() === 'takuzu' ? value - 1 : value);
      const label = spoken(
        position(row + 1, column + 1),
        content,
        given && $localize`:@@cell.given:given`,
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
        fill: region === undefined ? null : `var(--region-fill-${region % 8})`,
        letter: regions.indexOf(region!) === index ? letter : '',
      };
    });
  });
}
