// The client of the puzzle engine: lib/core compiled to a Web Worker (dart/engine.dart).
import { Injectable, InjectionToken, inject } from '@angular/core';

export type Difficulty = 'easy' | 'medium' | 'hard';

export interface Layouts {
  lightsout: { size: number; board: number[]; optimum: number };
  sudoku: { size: number; givens: number[] };
  takuzu: { size: number; givens: number[] };
  crowns: { size: number; regions: number[] };
  bridges: {
    size: number;
    islands: number[];
    numbers: number[];
    edges: [number, number][];
    /** For each edge, the edges that cross it. */
    crossing: number[][];
  };
  mines: { width: number; height: number; mines: number; start: number; view: number[] };
}

export type Kind = keyof Layouts;

/** A board between steps: cells, bridges per edge, or what Mines shows. */
export type Board<K extends Kind> = K extends 'mines'
  ? { view: number[]; flags: number[] }
  : number[];

export interface Hint {
  /** Null for Lights Out, whose presses are not explained. */
  technique: string | null;
  cell: number;
  value: number;
  focus: number[];
  evidence: number[];
  eliminated: number[];
  args: Record<string, unknown>;
}

export interface Walkthrough<K extends Kind> {
  start: Board<K>;
  steps: { hint: Hint; board: Board<K> }[];
}

/** A puzzle the user typed in; cells are in rows, 0 for empty. */
export interface Inputs {
  lightsout: { board: number[] };
  sudoku: { givens: number[] };
  takuzu: { size: number; givens: number[] };
  crowns: { size: number; regions: number[] };
  /** Island cells in reading order, with their numbers. At most size 10. */
  bridges: { size: number; islands: number[]; numbers: number[] };
  /** `view`: -1 for a hidden cell, else its number. `mines` is the total. */
  mines: { width: number; height: number; mines: number; view: number[] };
}

export type AnyKind = keyof Inputs;

/** The hidden cells forced to be safe or mines; `guess` if no safe one is left. */
export interface Forced {
  safe: number[];
  mines: number[];
  guess: boolean;
}

export interface Solved<K extends AnyKind = AnyKind> {
  /** `invalid`: not a puzzle, or it breaks a rule. `gaveUp`: nothing is claimed. */
  status: 'unique' | 'multiple' | 'none' | 'invalid' | 'gaveUp';
  /**
   * For `unique` and `multiple`: the full board; for Lights Out, 1 per light to
   * press; for Bridges, the bridges on each of `edges`; for Mines, what is
   * forced (`multiple` while any hidden cell is not).
   */
  solution: (K extends 'mines' ? Forced : number[]) | null;
  /** Bridges: the lines of the board, and for each the lines that cross it. */
  edges?: [number, number][];
  crossing?: number[][];
}

export const ENGINE_WORKER = new InjectionToken<() => Worker>('engine worker', {
  providedIn: 'root',
  // Relative to the base href.
  factory: () => () => new Worker('engine.js'),
});

interface Pending {
  resolve: (value: unknown) => void;
  reject: (error: Error) => void;
}

@Injectable({ providedIn: 'root' })
export class Engine {
  private readonly createWorker = inject(ENGINE_WORKER);
  private readonly pending = new Map<number, Pending>();
  private worker?: Worker;
  private lastId = 0;

  /** The start of a past day; `date` is `YYYY-MM-DD`. */
  daily<K extends Kind>(kind: K, date: string, difficulty: Difficulty): Promise<Layouts[K]> {
    return this.request({ op: 'daily', kind, date, difficulty });
  }

  walkthrough<K extends Kind>(
    kind: K,
    date: string,
    difficulty: Difficulty,
  ): Promise<Walkthrough<K>> {
    return this.request({ op: 'walkthrough', kind, date, difficulty });
  }

  solve<K extends AnyKind>(kind: K, input: Inputs[K]): Promise<Solved<K>> {
    return this.request({ op: 'solve', kind, input });
  }

  /** The cells that break a rule, with the player's `board` if there is one. */
  conflicts<K extends AnyKind>(kind: K, input: Inputs[K], board?: number[]): Promise<number[]> {
    return this.request({ op: 'conflicts', kind, input, board });
  }

  private request<T>(message: object): Promise<T> {
    const worker = (this.worker ??= this.start());
    const id = ++this.lastId;
    return new Promise<T>((resolve, reject) => {
      this.pending.set(id, { resolve: resolve as Pending['resolve'], reject });
      worker.postMessage({ id, ...message });
    });
  }

  private start(): Worker {
    const worker = this.createWorker();
    worker.onmessage = ({ data }: MessageEvent<{ id: number; ok?: unknown; error?: string }>) => {
      const waiting = this.pending.get(data.id);
      this.pending.delete(data.id);
      if (data.error === undefined) {
        waiting?.resolve(data.ok);
      } else {
        waiting?.reject(new Error(data.error));
      }
    };
    // Such as a script that does not load: fail what waits, and start afresh next time.
    worker.onerror = () => {
      worker.terminate();
      this.worker = undefined;
      for (const { reject } of this.pending.values()) {
        reject(new Error('The puzzle engine failed'));
      }
      this.pending.clear();
    };
    return worker;
  }
}
