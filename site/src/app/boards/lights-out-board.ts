// The Lights Out board, after lib/ui/lights_out_view.dart.
import { Component, computed, input, output } from '@angular/core';
import { Board, position, spoken } from './board';

const SIZE = 5;

@Component({
  selector: 'app-lights-out-board',
  template: `<div class="grid" role="group" [attr.aria-label]="name">
    @for (cell of cells(); track cell.index) {
      <button
        type="button"
        [class]="cell.classes"
        [attr.aria-label]="cell.label"
        [attr.aria-disabled]="!interactive() || null"
        [tabindex]="interactive() && cell.index === current() ? 0 : -1"
        (click)="tap(cell.index)"
        (focus)="current.set(cell.index)"
        (keydown)="key($event, cell.index)"
      >
        <!-- The shape tells on from off without relying on colour. -->
        <svg viewBox="0 0 24 24" aria-hidden="true">
          @if (cell.on) {
            <path
              d="M9 21h6v-1H9zm3-19a7 7 0 0 0-4 12.7V18h8v-3.3A7 7 0 0 0 12 2z"
              fill="currentColor"
            />
          } @else {
            <circle cx="12" cy="12" r="9" fill="none" stroke="currentColor" stroke-width="2" />
          }
        </svg>
      </button>
    }
  </div>`,
  styleUrl: './lights-out-board.css',
})
export class LightsOutBoard extends Board {
  /** The 25 lights: 1 is on. */
  readonly values = input.required<readonly number[]>();
  /** The lights to press, in a solver's answer. */
  readonly presses = input<readonly number[]>([]);
  /** The light that was tapped. */
  readonly press = output<number>();

  protected readonly name = $localize`:@@puzzle.lightsOut.name:Lights Out`;

  protected readonly cells = computed(() =>
    this.values().map((value, index) => ({
      index,
      on: value === 1,
      classes: [
        value ? 'on' : '',
        this.highlight(index) ?? '',
        this.target() === index || this.presses().includes(index) ? 'target' : '',
      ].join(' '),
      label: spoken(
        position(Math.floor(index / SIZE) + 1, (index % SIZE) + 1),
        value
          ? $localize`:@@lightsOut.lightOn:light on`
          : $localize`:@@lightsOut.lightOff:light off`,
        this.hintWords(index),
        this.presses().includes(index) && $localize`:@@cell.press:press this light`,
      ),
    })),
  );

  protected tap(cell: number): void {
    if (!this.interactive()) return;
    this.current.set(cell);
    this.press.emit(cell);
  }

  protected key(event: KeyboardEvent, cell: number): void {
    if (this.interactive()) this.arrows(event, cell, SIZE);
  }
}
