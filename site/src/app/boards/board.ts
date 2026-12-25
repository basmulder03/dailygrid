// What every board shares: the highlight inputs of a walkthrough, its spoken words and arrow keys.
import { Directive, booleanAttribute, input, signal } from '@angular/core';

/** How far a finger moves before a tap is no longer one, as in the app. */
export const TOUCH_SLOP = 18;

@Directive()
export abstract class Board {
  /** The cells (Bridges: islands) a hint looks at, uses and rules out. */
  readonly focus = input<readonly number[]>([]);
  readonly evidence = input<readonly number[]>([]);
  readonly eliminated = input<readonly number[]>([]);
  /** The cell a hint is about. */
  readonly target = input<number | null>(null);
  readonly interactive = input(false, { transform: booleanAttribute });

  /** The cell that Tab reaches; the arrow keys move it. */
  protected readonly current = signal(0);

  /** As in the app, eliminated cells look like the ones looked at. */
  protected highlight(cell: number): 'evidence' | 'focus' | null {
    if (this.evidence().includes(cell)) return 'evidence';
    return this.focus().includes(cell) || this.eliminated().includes(cell) ? 'focus' : null;
  }

  protected hintWords(cell: number): string | false {
    if (this.target() === cell) return $localize`:@@cell.hintTarget:hint target`;
    const highlight = this.highlight(cell);
    if (highlight === 'evidence') return $localize`:@@cell.hintEvidence:used by the hint`;
    return highlight === 'focus' && $localize`:@@cell.hintFocus:looked at by the hint`;
  }

  /** Moves the focus among the grid's buttons, `width` to a row. */
  protected arrows(event: KeyboardEvent, cell: number, width: number): void {
    const buttons = (event.currentTarget as HTMLElement).parentElement!.children;
    const column = cell % width;
    const next = {
      ArrowLeft: column > 0 ? cell - 1 : cell,
      ArrowRight: column < width - 1 ? cell + 1 : cell,
      ArrowUp: cell >= width ? cell - width : cell,
      ArrowDown: cell + width < buttons.length ? cell + width : cell,
    }[event.key];
    // With a modifier the key is the browser's, such as Alt+Left for back.
    if (next === undefined || event.ctrlKey || event.metaKey || event.altKey) return;
    event.preventDefault();
    this.current.set(next);
    (buttons[next] as HTMLElement).focus();
  }
}

export function position(row: number, column: number): string {
  return $localize`:@@cell.position:Row ${row}:row:, column ${column}:column:`;
}

/** The spoken label of a part of a board: the parts that apply, as a list. */
export function spoken(...parts: (string | false)[]): string {
  return parts
    .filter((part) => part !== false)
    .reduce((first, rest) => $localize`:@@list.pair:${first}:first:, ${rest}:rest:`);
}
