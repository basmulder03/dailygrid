import { TestBed } from '@angular/core/testing';
import { BridgeChange, BridgesBoard } from './bridges-board';

/**
 * A 3 by 3 sea, 40 px to a cell. Islands left, right, top and bottom of the
 * middle, where the line across (edge 0) and the one down (edge 1) cross.
 */
async function create(inputs: Record<string, unknown> = {}) {
  const fixture = TestBed.createComponent(BridgesBoard);
  const all = {
    size: 3,
    islands: [3, 5, 1, 7],
    numbers: [1, 1, 2, 2],
    edges: [
      [0, 1],
      [2, 3],
    ],
    crossing: [[1], [0]],
    bridges: [0, 0],
    interactive: true,
    ...inputs,
  };
  for (const [name, value] of Object.entries(all)) fixture.componentRef.setInput(name, value);
  const changes: BridgeChange[] = [];
  fixture.componentInstance.bridgeChange.subscribe((change) => changes.push(change));
  await fixture.whenStable();
  const host = fixture.nativeElement as HTMLElement;
  const sea = host.querySelector<HTMLElement>('.sea')!;
  sea.getBoundingClientRect = () => new DOMRect(0, 0, 120, 120);
  const buttons = [...sea.querySelectorAll('button')];
  return { fixture, host, sea, buttons, changes };
}

function pointer(on: Element, type: string, x: number, y: number) {
  const buttons = type === 'pointerup' ? 0 : 1;
  const init = { bubbles: true, clientX: x, clientY: y, detail: 1, buttons };
  const event = new MouseEvent(type, init);
  on.dispatchEvent(Object.assign(event, { pointerId: 1 }));
}

function tap(on: Element, x: number, y: number) {
  for (const type of ['pointerdown', 'pointerup', 'click']) pointer(on, type, x, y);
}

function drag(on: Element, from: [number, number], to: [number, number]) {
  pointer(on, 'pointerdown', ...from);
  pointer(on, 'pointermove', ...to);
  pointer(on, 'pointerup', ...to);
  pointer(on, 'click', ...to);
}

describe('BridgesBoard', () => {
  it('cycles the line tapped: one, two, then what a hint locked', async () => {
    const { fixture, sea, changes } = await create();
    tap(sea, 44, 60);
    fixture.componentRef.setInput('bridges', [1, 0]);
    tap(sea, 44, 60);
    fixture.componentRef.setInput('bridges', [2, 0]);
    fixture.componentRef.setInput('floors', [1, 0]);
    tap(sea, 44, 60);
    // An island and open water are no line.
    tap(sea, 20, 60);
    tap(sea, 100, 20);
    expect(changes).toEqual([
      { edge: 0, count: 1 },
      { edge: 0, count: 2 },
      { edge: 0, count: 1 },
    ]);
  });

  it('gives a crossing to the line that can be built, and builds none across', async () => {
    const { sea, buttons, changes } = await create({ bridges: [0, 1] });
    tap(sea, 60, 60);
    buttons[0].click();
    expect(changes).toEqual([{ edge: 1, count: 2 }]);
  });

  it('takes what crosses a line from the engine', async () => {
    const { buttons, changes } = await create({ bridges: [0, 1], crossing: [[], []] });
    buttons[0].click();
    expect(changes).toEqual([{ edge: 0, count: 1 }]);
  });

  it('adds a bridge the way a drag from an island went', async () => {
    const { sea, changes } = await create();
    drag(sea, [20, 60], [65, 65]);
    drag(sea, [60, 100], [62, 40]);
    // Too short, away from any neighbour, and not from an island.
    drag(sea, [20, 60], [35, 60]);
    drag(sea, [20, 60], [20, 110]);
    drag(sea, [44, 60], [100, 60]);
    expect(changes).toEqual([
      { edge: 0, count: 1 },
      { edge: 1, count: 1 },
    ]);
  });

  it('forgets a press let go off the board, and takes the next tap', async () => {
    const { sea, changes } = await create();
    pointer(sea, 'pointerdown', 100, 20);
    // Back over the board with no button down: the pointerup never came.
    sea.dispatchEvent(
      Object.assign(new MouseEvent('pointermove', { clientX: 100, clientY: 100 }), { pointerId: 1 }),
    );
    tap(sea, 44, 60);
    expect(changes).toEqual([{ edge: 0, count: 1 }]);
  });

  it('takes keys: a press cycles, arrows move between lines', async () => {
    const { fixture, buttons, changes } = await create();
    buttons[0].dispatchEvent(new KeyboardEvent('keydown', { key: 'ArrowRight', bubbles: true }));
    await fixture.whenStable();
    expect(buttons.map((b) => b.tabIndex)).toEqual([-1, 0]);
    buttons[1].click();
    expect(changes).toEqual([{ edge: 1, count: 1 }]);
  });

  it('leaves arrows with Ctrl, Meta or Alt to the browser', async () => {
    const { fixture, buttons } = await create();
    for (const modifier of [{ ctrlKey: true }, { metaKey: true }, { altKey: true }]) {
      const init = { key: 'ArrowRight', bubbles: true, cancelable: true, ...modifier };
      const event = new KeyboardEvent('keydown', init);
      buttons[0].dispatchEvent(event);
      expect(event.defaultPrevented).toBe(false);
    }
    await fixture.whenStable();
    expect(buttons.map((b) => b.tabIndex)).toEqual([0, -1]);
  });

  it('labels and marks the hint, and takes no input unless interactive', async () => {
    const { host, sea, buttons, changes } = await create({
      interactive: false,
      bridges: [2, 0],
      floors: [1, 0],
      hintEdge: 0,
      focus: [1],
      evidence: [0],
    });
    tap(sea, 44, 60);
    drag(sea, [20, 60], [100, 60]);
    buttons[0].click();
    expect(changes).toEqual([]);
    expect(buttons[0].getAttribute('aria-label')).toBe(
      'Line from row 2, column 1 to row 2, column 3, bridges 2, hint, locked, hint target',
    );
    const islands = [...host.querySelectorAll('.island')].map((i) => i.getAttribute('aria-label'));
    expect(islands.slice(0, 2)).toEqual([
      'Island at row 2, column 1, number 1, bridges 2, used by the hint',
      'Island at row 2, column 3, number 1, bridges 2, looked at by the hint',
    ]);
    expect(host.querySelectorAll('path.bridge').length).toBe(2);
    expect(host.querySelectorAll('path.hint').length).toBe(2);
    expect(host.querySelectorAll('rect.knot').length).toBe(1);
    expect(host.querySelector('g.evidence')).toBeTruthy();
  });
});
