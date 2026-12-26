import { TestBed } from '@angular/core/testing';
import { ActivatedRoute, convertToParamMap } from '@angular/router';
import { Engine, Solved } from '../engine';
import { SETTLE_AFTER, Solvers } from './solvers';

async function create(puzzle?: string) {
  const answers: ((solved: Solved) => void)[] = [];
  const engine = {
    solve: vi.fn(() => new Promise<Solved>((resolve) => answers.push(resolve))),
    // Two equal digits in the first row clash.
    conflicts: vi.fn(async (_kind: string, input: { givens: number[] }) =>
      input.givens[0] && input.givens[0] === input.givens[1] ? [0, 1] : [],
    ),
  };
  const route = { snapshot: { queryParamMap: convertToParamMap(puzzle ? { puzzle } : {}) } };
  TestBed.configureTestingModule({
    providers: [
      { provide: Engine, useValue: engine },
      { provide: ActivatedRoute, useValue: route },
    ],
  });
  const fixture = TestBed.createComponent(Solvers);
  const host = fixture.nativeElement as HTMLElement;
  // Twice: the second round shows what the engine answered to what the first one asked.
  const wait = async (ms = 0) => {
    for (const time of [ms, 0]) {
      await vi.advanceTimersByTimeAsync(time);
      fixture.detectChanges();
    }
  };
  const click = async (selector: string, at = 0) => {
    host.querySelectorAll<HTMLElement>(selector)[at].click();
    await wait();
  };
  const choose = async (name: string, value: string) => {
    const select = host.querySelector<HTMLSelectElement>(`select[name=${name}]`)!;
    select.value = value;
    select.dispatchEvent(new Event('change'));
    await wait();
  };
  const status = () => host.querySelector('[role=status]')!.textContent!.trim();
  const wrong = () => host.querySelectorAll('.wrong').length;
  await wait();
  return { host, engine, answers, wait, click, choose, status, wrong };
}

describe('Solvers', () => {
  beforeEach(() => vi.useFakeTimers());
  afterEach(() => vi.useRealTimers());

  it('starts with the puzzle that the address names', async () => {
    const { host } = await create('sudoku');

    expect(host.querySelector<HTMLSelectElement>('select[name=puzzle]')!.value).toBe('sudoku');
  });

  it('marks a rule break only once it has stood, or another cell is chosen', async () => {
    const { click, choose, wait, wrong } = await create();
    await choose('puzzle', 'sudoku');
    const cell = (at: number) => click('.grid button', at);
    const five = () => click('.keys button', 4);
    await cell(0);
    await five();
    await cell(1);
    await five();
    await wait(SETTLE_AFTER - 1);
    expect(wrong()).toBe(0);
    await wait(1);
    expect(wrong()).toBe(2);

    await click('.keys button', 9);
    await five();
    expect(wrong()).toBe(0);
    await cell(2);
    expect(wrong()).toBe(2);
  });

  it('calls a Lights Out answer a shortest way, and drops the answer to an edited board', async () => {
    const { host, engine, answers, click, status, wait } = await create();
    const light = () => click('.grid button');
    const solve = () => click('.solve');
    const solved: Solved = { status: 'unique', solution: [1, ...Array(24).fill(0)] };
    await light();
    await solve();
    await light();
    answers[0](solved);
    await wait();
    expect(status()).toBe('');
    expect(host.querySelector('h2')).toBeNull();

    await light();
    await solve();
    answers[1](solved);
    await wait();
    expect(status()).toContain('shortest way');
    expect(status()).not.toContain('one solution');
    expect(host.querySelectorAll('.target').length).toBe(1);
    expect(engine.solve).toHaveBeenLastCalledWith('lightsout', {
      board: [1, ...Array(24).fill(0)],
    });
    await light();
    expect(status()).toBe('');
  });

  it('paints Crowns regions and solves only a fully painted board', async () => {
    const { host, engine, answers, click, choose, status, wait } = await create();
    await choose('puzzle', 'crowns');
    const solve = host.querySelector<HTMLButtonElement>('.solve')!;
    expect(solve.disabled).toBe(true);
    expect(status()).toBe('Paint every cell first.');
    for (let cell = 0; cell < 36; cell++) await click('app-grid-board .grid button', cell);
    await click('.palette button', 1);
    await click('app-grid-board .grid button', 35);
    await click('.solve');
    const regions = [...Array(35).fill(0), 1];
    expect(engine.solve).toHaveBeenLastCalledWith('crowns', { size: 6, regions });
    answers[0]({ status: 'invalid', solution: null });
    await wait();
    expect(status()).toContain('every region');
  });

  it('says when the solver gave up', async () => {
    const { answers, click, choose, status, wait } = await create();
    await choose('puzzle', 'takuzu');
    await click('.solve');
    answers[0]({ status: 'gaveUp', solution: null });
    await wait();
    expect(status()).toContain('gave up');
  });

  it('enters Bridges islands and shows the bridges of the answer', async () => {
    const { host, engine, answers, click, choose, status, wait } = await create();
    await choose('puzzle', 'bridges');
    await choose('size', '2');
    for (const cell of [0, 1]) {
      await click('.grid button', cell);
      await click('.keys button', 0);
    }
    await click('.solve');
    expect(engine.solve).toHaveBeenLastCalledWith('bridges', {
      size: 2,
      islands: [0, 1],
      numbers: [1, 1],
    });
    answers[0]({ status: 'unique', solution: [1], edges: [[0, 1]], crossing: [[]] });
    await wait();
    expect(status()).toContain('exactly one');
    expect(host.querySelectorAll('app-bridges-board .bridge').length).toBe(1);
  });

  it('asks for Mines numbers and a total, and says when a guess is needed', async () => {
    const { host, engine, answers, click, choose, status, wait } = await create();
    await choose('puzzle', 'mines');
    await choose('size', '3');
    await choose('height', '1');
    const total = host.querySelector<HTMLInputElement>('input[name=mines]')!;
    total.value = '1';
    total.dispatchEvent(new Event('input'));
    await click('.grid button', 1);
    // The second key is the number 1.
    await click('.keys button', 1);
    await click('.solve');
    expect(engine.solve).toHaveBeenLastCalledWith('mines', {
      width: 3,
      height: 1,
      mines: 1,
      view: [-1, 1, -1],
    });
    answers[0]({ status: 'multiple', solution: { safe: [], mines: [], guess: true } });
    await wait();
    expect(status()).toContain('is a guess');
    answers.length = 0;
    await click('.solve');
    answers[0]({ status: 'multiple', solution: { safe: [0], mines: [2], guess: false } });
    await wait();
    const cells = host.querySelectorAll('app-mines-board button');
    expect(cells[0].getAttribute('aria-label')).toContain('certainly safe');
    expect(cells[2].getAttribute('aria-label')).toContain('certainly a mine');
  });

  it('marks a Mines mistake, and takes it back, while the total is not one', async () => {
    const { host, engine, click, choose, wait, wrong } = await create();
    // A 1 by 3 row: its middle cell touches two others at most.
    engine.conflicts.mockImplementation(async (_kind, input) =>
      (input as unknown as { view: number[] }).view[1] > 2 ? [1] : [],
    );
    await choose('puzzle', 'mines');
    await choose('size', '3');
    await choose('height', '1');
    const total = host.querySelector<HTMLInputElement>('input[name=mines]')!;
    total.value = '';
    total.dispatchEvent(new Event('input'));
    await click('.grid button', 1);
    await click('.keys button', 3);
    await wait(SETTLE_AFTER);
    expect(wrong()).toBe(1);
    expect(engine.conflicts).toHaveBeenLastCalledWith('mines', {
      width: 3,
      height: 1,
      mines: 3,
      view: [-1, 3, -1],
    });

    await click('.keys button', 1);
    await wait(SETTLE_AFTER);
    expect(wrong()).toBe(0);
  });
});
