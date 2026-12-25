// What every board shares: the highlight inputs of a walkthrough, and its spoken words.
import { Directive, input } from '@angular/core';

@Directive()
export abstract class Board {
  /** The cells (Bridges: islands) a hint looks at, uses and rules out. */
  readonly focus = input<readonly number[]>([]);
  readonly evidence = input<readonly number[]>([]);
  readonly eliminated = input<readonly number[]>([]);
  /** The cell a hint is about. */
  readonly target = input<number | null>(null);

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
