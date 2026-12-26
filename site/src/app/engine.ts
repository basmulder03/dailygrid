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
    return this.request('daily', kind, date, difficulty);
  }

  walkthrough<K extends Kind>(
    kind: K,
    date: string,
    difficulty: Difficulty,
  ): Promise<Walkthrough<K>> {
    return this.request('walkthrough', kind, date, difficulty);
  }

  private request<T>(op: string, kind: Kind, date: string, difficulty: Difficulty): Promise<T> {
    const worker = (this.worker ??= this.start());
    const id = ++this.lastId;
    return new Promise<T>((resolve, reject) => {
      this.pending.set(id, { resolve: resolve as Pending['resolve'], reject });
      worker.postMessage({ id, op, kind, date, difficulty });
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
