import { TestBed } from '@angular/core/testing';
import { CellChange, GridBoard } from './grid-board';

/** A board of `size` cells a side, each drawn 40 px wide. */
async function create(inputs: Record<string, unknown>) {
  const fixture = TestBed.createComponent(GridBoard);
  const size = inputs['size'] as number;
  const all = { values: Array(size * size).fill(0), interactive: true, ...inputs };
  for (const [name, value] of Object.entries(all)) fixture.componentRef.setInput(name, value);
  const changes: CellChange[] = [];
  fixture.componentInstance.cellChange.subscribe((change) => changes.push(change));
  await fixture.whenStable();
  const host = fixture.nativeElement as HTMLElement;
  const grid = host.querySelector<HTMLElement>('.grid')!;
  grid.getBoundingClientRect = () => new DOMRect(0, 0, size * 40, size * 40);
  const cells = [...grid.querySelectorAll('button')];
  return { fixture, host, grid, cells, changes };
}

function pointer(on: Element, type: string, column: number, row: number, pointerId = 1) {
  const event = new MouseEvent(type, {
    bubbles: true,
    buttons: type === 'pointerup' ? 0 : 1,
    clientX: column * 40 + 20,
    clientY: row * 40 + 20,
  });
  on.dispatchEvent(Object.assign(event, { pointerId }));
}

const click = (on: Element) => on.dispatchEvent(new MouseEvent('click', { detail: 1 }));
const press = (on: Element, key: string, modifiers: KeyboardEventInit = {}) =>
  on.dispatchEvent(
    new KeyboardEvent('keydown', { key, bubbles: true, cancelable: true, ...modifiers }),
  );

describe('GridBoard', () => {
  const crowns = { kind: 'crowns', size: 3, regions: [0, 0, 1, 0, 1, 1, 2, 2, 2] };

  it('shows Takuzu digits and marks the givens', async () => {
    const values = [1, 2, 0, 0];
    const { cells } = await create({ kind: 'takuzu', size: 2, values, givens: [1] });
    expect(cells.map((c) => c.textContent!.trim())).toEqual(['0', '1', '', '']);
    expect(cells[0].getAttribute('aria-label')).toBe('Row 1, column 1, 0, given');
    expect(cells[0].classList).toContain('given');
  });

  it('cycles a Crowns cell on taps: cross, crown, empty', async () => {
    const { fixture, cells, changes } = await create(crowns);
    click(cells[4]);
    fixture.componentRef.setInput('crosses', [4]);
    click(cells[4]);
    fixture.componentRef.setInput('values', [0, 0, 0, 0, 1, 0, 0, 0, 0]);
    click(cells[4]);
    expect(changes).toEqual([
      { cell: 4, value: 0, cross: true },
      { cell: 4, value: 1, cross: false },
      { cell: 4, value: 0, cross: false },
    ]);
  });

  it('cycles Takuzu and leaves givens alone', async () => {
    const values = [1, 2, 0, 0];
    const { cells, changes } = await create({ kind: 'takuzu', size: 2, values, givens: [1] });
    cells.forEach(click);
    expect(changes).toEqual([
      { cell: 1, value: 0 },
      { cell: 2, value: 1 },
      { cell: 3, value: 1 },
    ]);
  });

  it('crosses out every empty cell a swipe passes, once', async () => {
    const { grid, cells, changes } = await create({
      ...crowns,
      values: [0, 1, 0, 0, 0, 0, 0, 0, 0],
    });
    pointer(cells[0], 'pointerdown', 0, 0);
    // A second finger is ignored.
    pointer(cells[6], 'pointerdown', 0, 2, 2);
    pointer(grid, 'pointermove', 0, 2, 2);
    // One fast move over the whole row, and back.
    pointer(grid, 'pointermove', 2, 0);
    pointer(grid, 'pointermove', 0, 0);
    pointer(grid, 'pointerup', 0, 0);
    click(cells[0]);
    expect(changes).toEqual([
      { cell: 0, value: 0, cross: true, join: false },
      { cell: 2, value: 0, cross: true, join: true },
    ]);
  });

  it('erases with a swipe that starts on a cross, and keeps a short move a tap', async () => {
    const { grid, cells, changes } = await create({ ...crowns, crosses: [0, 1] });
    pointer(cells[0], 'pointerdown', 0, 0);
    pointer(grid, 'pointermove', 2, 0);
    pointer(grid, 'pointerup', 2, 0);
    expect(changes.map((c) => [c.cell, c.cross])).toEqual([
      [0, false],
      [1, false],
    ]);
    pointer(cells[3], 'pointerdown', 0, 1);
    pointer(grid, 'pointermove', 0.2, 1);
    pointer(grid, 'pointerup', 0.2, 1);
    click(cells[3]);
    expect(changes[2]).toEqual({ cell: 3, value: 0, cross: true });
  });

  it('does not swipe in Takuzu', async () => {
    const { grid, cells, changes } = await create({ kind: 'takuzu', size: 2 });
    pointer(cells[0], 'pointerdown', 0, 0);
    pointer(grid, 'pointermove', 1, 0);
    expect(changes).toEqual([]);
  });

  it('enters Sudoku digits by key and keyboard, never by tap', async () => {
    const { host, cells, changes } = await create({ kind: 'sudoku', size: 9 });
    click(cells[10]);
    host.querySelector<HTMLElement>('[aria-label="Enter 5"]')!.click();
    press(cells[10], 'ArrowRight');
    press(cells[11], '7');
    expect(changes).toEqual([
      { cell: 10, value: 5 },
      { cell: 11, value: 7 },
    ]);
  });

  it('selects a new hint target for the keypad, until a tap moves it', async () => {
    const { fixture, host, cells, changes } = await create({ kind: 'sudoku', size: 9 });
    const enter = () => host.querySelector<HTMLElement>('[aria-label="Enter 5"]')!.click();
    click(cells[10]);
    fixture.componentRef.setInput('target', 20);
    await fixture.whenStable();
    expect(cells[20].getAttribute('aria-current')).toBe('true');
    enter();
    click(cells[30]);
    await fixture.whenStable();
    expect(cells[30].getAttribute('aria-current')).toBe('true');
    expect(cells[20].getAttribute('aria-current')).toBeNull();
    enter();
    // The selection stays when the hint closes.
    fixture.componentRef.setInput('target', null);
    await fixture.whenStable();
    enter();
    expect(changes.map((c) => c.cell)).toEqual([20, 30, 30]);
  });

  it('drops a mouse swipe that was let go outside the board', async () => {
    const { grid, cells, changes } = await create(crowns);
    pointer(cells[0], 'pointerdown', 0, 0);
    // Back over the board with no button down: the pointerup never came.
    grid.dispatchEvent(
      Object.assign(new MouseEvent('pointermove', { clientX: 100, clientY: 20 }), { pointerId: 1 }),
    );
    expect(changes).toEqual([]);
    pointer(cells[3], 'pointerdown', 0, 1);
    pointer(grid, 'pointermove', 1, 1);
    expect(changes.map((c) => c.cell)).toEqual([3, 4]);
  });

  it('keeps the page scrollable over a Crowns board that takes no input', async () => {
    const { fixture, grid } = await create({ ...crowns, interactive: false });
    expect(grid.classList).not.toContain('interactive');
    fixture.componentRef.setInput('interactive', true);
    await fixture.whenStable();
    expect(grid.classList).toContain('interactive');
  });

  it('leaves key combinations to the browser', async () => {
    const { cells, changes } = await create({ kind: 'sudoku', size: 9 });
    for (const modifier of ['ctrlKey', 'metaKey', 'altKey']) {
      expect(press(cells[0], '5', { [modifier]: true })).toBe(true);
      expect(press(cells[0], 'ArrowRight', { [modifier]: true })).toBe(true);
    }
    expect(changes).toEqual([]);
    expect(cells[0].tabIndex).toBe(0);
  });

  it('labels highlighted cells and takes no input unless interactive', async () => {
    const { cells, changes } = await create({
      ...crowns,
      interactive: false,
      focus: [1],
      evidence: [2],
      eliminated: [3],
      target: 4,
      crosses: [3],
    });
    click(cells[0]);
    expect(changes).toEqual([]);
    expect(cells.slice(0, 5).map((c) => c.getAttribute('aria-label'))).toEqual([
      'Row 1, column 1, empty, region A',
      'Row 1, column 2, empty, region A, looked at by the hint',
      'Row 1, column 3, empty, region B, used by the hint',
      'Row 2, column 1, empty, region A, looked at by the hint, no crown',
      'Row 2, column 2, empty, region B, hint target',
    ]);
    expect(cells[2].classList).toContain('evidence');
    expect(cells[4].getAttribute('aria-current')).toBe('true');
    expect(cells.every((c) => c.tabIndex === -1)).toBe(true);
  });

  it('paints regions by tap, swipe and letter, over unpainted cells too', async () => {
    const regions = [0, -1, -1, -1];
    const { grid, cells, changes } = await create({ kind: 'crowns', size: 2, regions, paint: 1 });
    expect(cells[1].getAttribute('aria-label')).toBe('Row 1, column 2, empty');
    click(cells[0]);
    pointer(grid, 'pointerdown', 0, 1);
    pointer(grid, 'pointermove', 1, 1);
    pointer(grid, 'pointerup', 1, 1);
    press(cells[1], 'a');
    press(cells[1], 'c');
    expect(changes.map((c) => [c.cell, c.value])).toEqual([
      [0, 1],
      [2, 1],
      [3, 1],
      [1, 0],
    ]);
  });

  it('draws no region border between two unpainted cells', async () => {
    const regions = [0, -1, -1, -1];
    const { cells } = await create({ kind: 'crowns', size: 2, regions, paint: 0 });
    const borders = cells.map((cell) =>
      ['right', 'bottom'].filter((side) => cell.classList.contains(side)),
    );
    expect(borders).toEqual([['right', 'bottom'], [], [], []]);
  });

  it('marks the cells that break a rule', async () => {
    const { cells } = await create({ kind: 'sudoku', size: 2, values: [1, 1, 0, 0], wrong: [1] });
    expect(cells[1].classList).toContain('wrong');
    expect(cells[1].getAttribute('aria-label')).toBe('Row 1, column 2, 1, mistake');
  });
});
