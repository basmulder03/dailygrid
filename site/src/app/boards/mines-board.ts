// The Mines board and its count of mines left, after lib/ui/mines_board.dart.
import { Component, DestroyRef, computed, inject, input, output } from '@angular/core';
import { Board, TOUCH_SLOP, position, spoken } from './board';

/** How long a finger rests on a cell to flag it, as in the app. */
export const HOLD_TO_FLAG = 300;

/** What a view shows instead of a number: lib/core/mines_solver.dart. */
const HIDDEN = -1;
const MINE = -2;

@Component({
  selector: 'app-mines-board',
  template: `<div
      class="grid"
      role="group"
      [attr.aria-label]="name"
      [style.--width]="width()"
      (pointermove)="move($event)"
      (pointerup)="end($event)"
      (pointercancel)="end($event)"
      (pointerleave)="end($event)"
    >
      @for (cell of cells(); track cell.index) {
        <button
          type="button"
          [class]="cell.classes"
          [attr.aria-label]="cell.label"
          [attr.aria-disabled]="!cell.active || null"
          [attr.aria-keyshortcuts]="cell.active ? 'F' : null"
          [tabindex]="interactive() && cell.index === current() ? 0 : -1"
          (pointerdown)="down($event, cell.index)"
          (click)="tap(cell.index, $event)"
          (contextmenu)="menu($event, cell.index)"
          (focus)="current.set(cell.index)"
          (keydown)="key($event, cell.index)"
        >
          @if (cell.flagged) {
            <svg viewBox="0 0 24 24" aria-hidden="true">
              <path d="M14 6l-1-2H5v17h2v-7h5l1 2h7V6z" />
            </svg>
          } @else if (cell.safe) {
            <svg viewBox="0 0 24 24" aria-hidden="true">
              <path d="M9 16l-4-4-2 2 6 6L21 8l-2-2z" />
            </svg>
          } @else if (cell.value === mine) {
            <svg viewBox="0 0 24 24" aria-hidden="true">
              <path
                d="M12 1l3 4h5v5l3 2-3 3v5h-5l-3 3-3-3H4v-5l-3-3 3-2V5h5zm0 6a5 5 0 1 0 0 10 5 5 0 0 0 0-10z"
              />
            </svg>
          } @else if (cell.value > 0) {
            {{ cell.value }}
          }
          @if (cell.locked) {
            <svg class="lock" viewBox="0 0 24 24" aria-hidden="true">
              <path d="M5 10h2V7a5 5 0 0 1 10 0v3h2v12H5zm4 0h6V7a3 3 0 0 0-6 0z" />
            </svg>
          }
        </button>
      }
    </div>
    @if (interactive()) {
      <p>{{ left() }}</p>
    }`,
  styleUrl: './mines-board.css',
})
export class MinesBoard extends Board {
  readonly width = input.required<number>();
  /** How many mines the board hides. */
  readonly mines = input.required<number>();
  /** Per cell its number, -1 while covered, or -2 for an opened mine. */
  readonly view = input.required<readonly number[]>();
  readonly flags = input<readonly number[]>([]);
  /** Cells a hint filled, which stay as they are. */
  readonly locked = input<readonly number[]>([]);
  /** In a solver's answer, the hidden cells that are certainly safe, and certainly mines. */
  readonly safe = input<readonly number[]>([]);
  readonly mined = input<readonly number[]>([]);
  readonly cellOpen = output<number>();
  readonly cellFlag = output<number>();

  protected readonly mine = MINE;
  protected readonly name = $localize`:@@puzzle.mines.name:Mines`;

  /** The finger or button that is down, until it lifts or wanders off. */
  private press: { pointer: number; x: number; y: number } | null = null;
  private timer?: ReturnType<typeof setTimeout>;
  /** The last press flagged or wandered off: its click and menu do nothing. */
  private spent = false;

  constructor() {
    super();
    inject(DestroyRef).onDestroy(() => clearTimeout(this.timer));
  }

  protected readonly left = computed(() => {
    const shown = this.view().filter((value) => value === MINE).length;
    const count = this.mines() - this.flags().length - shown;
    return $localize`:@@mines.left:Mines left: ${count}:count:`;
  });

  protected readonly cells = computed(() => {
    const width = this.width();
    return this.view().map((value, index) => {
      const mined = this.mined().includes(index);
      const safe = this.safe().includes(index);
      const flagged = mined || this.flags().includes(index);
      const locked = this.locked().includes(index);
      const hidden = value === HIDDEN;
      const classes = [
        hidden ? 'hidden' : value === MINE ? 'mine' : '',
        this.highlight(index) ?? '',
        this.target() === index || safe || mined ? 'target' : '',
      ].join(' ');
      const content = safe
        ? $localize`:@@mines.safe:certainly safe`
        : mined
          ? $localize`:@@mines.mined:certainly a mine`
          : flagged
            ? $localize`:@@mines.flagged:flagged`
            : hidden
              ? $localize`:@@mines.hidden:hidden`
              : value === MINE
                ? $localize`:@@mines.mistake:mine, mistake`
                : value === 0
                  ? $localize`:@@cell.empty:empty`
                  : value === 1
                    ? $localize`:@@mines.oneAround:1 mine around`
                    : $localize`:@@mines.around:${value}:count: mines around`;
      const label = spoken(
        position(Math.floor(index / width) + 1, (index % width) + 1),
        content,
        locked && $localize`:@@cell.hintLocked:hint, locked`,
        this.hintWords(index),
      );
      const active = this.interactive() && hidden && !locked;
      return { index, value, flagged, safe, locked, active, classes, label };
    });
  });

  private open(cell: number): void {
    const { active, flagged } = this.cells()[cell];
    // A flag protects its cell.
    if (active && !flagged) this.cellOpen.emit(cell);
  }

  private flag(cell: number): void {
    if (!this.cells()[cell].active) return;
    navigator.vibrate?.(20);
    this.cellFlag.emit(cell);
  }

  protected tap(cell: number, event: MouseEvent): void {
    // A key's click has no detail.
    if (this.spent && event.detail) return;
    this.current.set(cell);
    this.open(cell);
  }

  protected down(event: PointerEvent, cell: number): void {
    // One finger at a time.
    if (this.press) return;
    this.spent = false;
    if (event.button !== 0 || !this.cells()[cell].active) return;
    const { pointerId: pointer, clientX: x, clientY: y } = event;
    this.press = { pointer, x, y };
    this.timer = setTimeout(() => {
      this.spent = true;
      this.flag(cell);
    }, HOLD_TO_FLAG);
  }

  protected move(event: PointerEvent): void {
    const press = this.press;
    if (press?.pointer !== event.pointerId) return;
    if (Math.hypot(event.clientX - press.x, event.clientY - press.y) <= TOUCH_SLOP) return;
    this.spent = true;
    this.end(event);
  }

  protected end(event: PointerEvent): void {
    if (this.press?.pointer !== event.pointerId) return;
    clearTimeout(this.timer);
    this.press = null;
  }

  /** A right click, or the menu a long touch or a screen reader asks for. */
  protected menu(event: Event, cell: number): void {
    event.preventDefault();
    if (this.spent) return;
    if (this.press) {
      // Still down: this is the hold, ahead of the timer.
      this.spent = true;
      clearTimeout(this.timer);
    }
    this.flag(cell);
  }

  protected key(event: KeyboardEvent, cell: number): void {
    if (!this.interactive()) return;
    this.spent = false;
    if (event.key === 'f' || event.key === 'F') {
      if (!event.ctrlKey && !event.metaKey && !event.altKey && !event.repeat) this.flag(cell);
    } else {
      this.arrows(event, cell, this.width());
    }
  }
}
