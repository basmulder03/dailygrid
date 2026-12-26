import { TestBed } from '@angular/core/testing';
import { BridgesBoard } from './bridges-board';

/**
 * A 3 by 3 sea, Islands left, right, top and bottom of the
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
    bridges: [0, 0],
    ...inputs,
  };
  for (const [name, value] of Object.entries(all)) fixture.componentRef.setInput(name, value);
  await fixture.whenStable();
  const host = fixture.nativeElement as HTMLElement;
  const buttons = [...host.querySelectorAll('button')];
  return { host, buttons };
}

describe('BridgesBoard', () => {
  it('draws and labels the board and its hint', async () => {
    const { host, buttons } = await create({
      bridges: [2, 0],
      floors: [1, 0],
      hintEdge: 0,
      focus: [1],
      evidence: [0],
    });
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
