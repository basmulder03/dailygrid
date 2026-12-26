import { TestBed } from '@angular/core/testing';
import { ENGINE_WORKER, Engine } from './engine';

class MockWorker {
  readonly sent: unknown[] = [];
  onmessage?: (event: { data: unknown }) => void;
  onerror?: () => void;
  terminated = false;

  postMessage(message: unknown): void {
    this.sent.push(message);
  }

  terminate(): void {
    this.terminated = true;
  }
}

describe('Engine', () => {
  let workers: MockWorker[];
  let engine: Engine;

  beforeEach(() => {
    workers = [];
    const create = () => {
      workers.push(new MockWorker());
      return workers.at(-1);
    };
    TestBed.configureTestingModule({ providers: [{ provide: ENGINE_WORKER, useValue: create }] });
    engine = TestBed.inject(Engine);
  });

  it('matches answers to requests by id, on one worker', async () => {
    const daily = engine.daily('sudoku', '2026-12-01', 'easy');
    const walkthrough = engine.walkthrough('takuzu', '2026-12-02', 'hard');

    expect(workers.length).toBe(1);
    expect(workers[0].sent).toEqual([
      { id: 1, op: 'daily', kind: 'sudoku', date: '2026-12-01', difficulty: 'easy' },
      { id: 2, op: 'walkthrough', kind: 'takuzu', date: '2026-12-02', difficulty: 'hard' },
    ]);
    workers[0].onmessage?.({ data: { id: 2, ok: 'second' } });
    workers[0].onmessage?.({ data: { id: 1, ok: 'first' } });
    await expect(daily).resolves.toBe('first');
    await expect(walkthrough).resolves.toBe('second');
  });

  it('asks to solve and check a typed-in puzzle', async () => {
    const input = { givens: [1] };
    const solved = engine.solve('sudoku', input);
    void engine.conflicts('sudoku', input, [2]);

    expect(workers[0].sent).toEqual([
      { id: 1, op: 'solve', kind: 'sudoku', input },
      { id: 2, op: 'conflicts', kind: 'sudoku', input, board: [2] },
    ]);
    workers[0].onmessage?.({ data: { id: 1, ok: { status: 'none', solution: null } } });
    await expect(solved).resolves.toEqual({ status: 'none', solution: null });
  });

  it('rejects with the error of the engine', async () => {
    const daily = engine.daily('mines', '9999-01-01', 'easy');
    workers[0].onmessage?.({ data: { id: 1, error: 'not available' } });
    await expect(daily).rejects.toThrow('not available');
  });

  it('fails what waits when the worker breaks, then starts another', async () => {
    const daily = engine.daily('crowns', '2026-12-01', 'easy');
    workers[0].onerror?.();
    await expect(daily).rejects.toThrow('engine failed');
    expect(workers[0].terminated).toBe(true);

    void engine.daily('crowns', '2026-12-01', 'easy');
    expect(workers.length).toBe(2);
  });
});
