import { TestBed } from '@angular/core/testing';
import { HOLD_TO_FLAG, MinesBoard } from './mines-board';

/** A 3 by 2 board: covered, but for a 0, a 2 and an opened mine. */
async function create(inputs: Record<string, unknown> = {}) {
  const fixture = TestBed.createComponent(MinesBoard);
  const view = [-1, -1, -1, 0, 2, -2];
  const all = { width: 3, mines: 3, view, interactive: true, ...inputs };
  for (const [name, value] of Object.entries(all)) fixture.componentRef.setInput(name, value);
  const moves: string[] = [];
  fixture.componentInstance.cellOpen.subscribe((cell) => moves.push(`open ${cell}`));
  fixture.componentInstance.cellFlag.subscribe((cell) => moves.push(`flag ${cell}`));
  await fixture.whenStable();
  const host = fixture.nativeElement as HTMLElement;
  const cells = [...host.querySelectorAll('button')];
  return { fixture, host, cells, moves };
}

function pointer(on: Element, type: string, x = 0, button = 0) {
  const event = new MouseEvent(type, { bubbles: true, clientX: x, button });
  on.dispatchEvent(Object.assign(event, { pointerId: 1 }));
}

const click = (on: Element) => on.dispatchEvent(new MouseEvent('click', { detail: 1 }));
const menu = (on: Element) => {
  const event = new MouseEvent('contextmenu', { bubbles: true, cancelable: true });
  on.dispatchEvent(event);
  return event.defaultPrevented;
};

describe('MinesBoard', () => {
  afterEach(() => vi.useRealTimers());

  it('opens on a tap, but not a flagged, open or locked cell', async () => {
    const { cells, moves } = await create({ flags: [1], locked: [2] });
    cells.forEach(click);
    expect(moves).toEqual(['open 0']);
  });

  it('flags on a hold, once, and the click that follows does not open', async () => {
    const { cells, moves } = await create();
    vi.useFakeTimers();
    pointer(cells[0], 'pointerdown');
    vi.advanceTimersByTime(HOLD_TO_FLAG);
    expect(menu(cells[0])).toBe(true);
    pointer(cells[0], 'pointerup');
    click(cells[0]);
    expect(moves).toEqual(['flag 0']);
  });

  it('does not flag after a short press or a finger that moves away', async () => {
    const { cells, moves } = await create();
    vi.useFakeTimers();
    pointer(cells[0], 'pointerdown');
    pointer(cells[0], 'pointerup');
    click(cells[0]);
    pointer(cells[1], 'pointerdown');
    pointer(cells[1], 'pointermove', 40);
    vi.advanceTimersByTime(HOLD_TO_FLAG);
    click(cells[1]);
    expect(moves).toEqual(['open 0']);
  });

  it('flags once on a menu that beats the timer, on a right click and with F', async () => {
    const { cells, moves } = await create();
    vi.useFakeTimers();
    pointer(cells[0], 'pointerdown');
    menu(cells[0]);
    vi.advanceTimersByTime(HOLD_TO_FLAG);
    pointer(cells[0], 'pointerup');
    pointer(cells[1], 'pointerdown', 0, 2);
    menu(cells[1]);
    cells[2].dispatchEvent(new KeyboardEvent('keydown', { key: 'f' }));
    expect(moves).toEqual(['flag 0', 'flag 1', 'flag 2']);
  });

  it('does not flag with Alt+F, which belongs to the browser', async () => {
    const { cells, moves } = await create();
    cells[0].dispatchEvent(new KeyboardEvent('keydown', { key: 'f', altKey: true }));
    expect(moves).toEqual([]);
  });

  it('labels and counts, and takes no input unless interactive', async () => {
    const { fixture, host, cells, moves } = await create({ flags: [1], locked: [1], target: 0 });
    expect(cells.map((c) => c.getAttribute('aria-label'))).toEqual([
      'Row 1, column 1, hidden, hint target',
      'Row 1, column 2, flagged, hint, locked',
      'Row 1, column 3, hidden',
      'Row 2, column 1, empty',
      'Row 2, column 2, 2 mines around',
      'Row 2, column 3, mine, mistake',
    ]);
    expect(host.querySelector('p')!.textContent).toBe('Mines left: 1');
    fixture.componentRef.setInput('interactive', false);
    await fixture.whenStable();
    click(cells[0]);
    menu(cells[0]);
    expect(moves).toEqual([]);
    expect(cells.every((c) => c.tabIndex === -1)).toBe(true);
  });
});
