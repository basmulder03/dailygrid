import { TestBed } from '@angular/core/testing';
import { LightsOutBoard } from './lights-out-board';

async function create(inputs: Record<string, unknown> = {}) {
  const fixture = TestBed.createComponent(LightsOutBoard);
  const values = [1, ...Array(24).fill(0)];
  const all = { values, interactive: true, ...inputs };
  for (const [name, value] of Object.entries(all)) fixture.componentRef.setInput(name, value);
  const presses: number[] = [];
  fixture.componentInstance.press.subscribe((cell) => presses.push(cell));
  await fixture.whenStable();
  const cells = [...(fixture.nativeElement as HTMLElement).querySelectorAll('button')];
  return { fixture, cells, presses };
}

const press = (on: Element, key: string) =>
  on.dispatchEvent(new KeyboardEvent('keydown', { key, bubbles: true }));

describe('LightsOutBoard', () => {
  it('reports taps and moves with the arrow keys', async () => {
    const { fixture, cells, presses } = await create();
    cells[7].click();
    expect(presses).toEqual([7]);
    press(cells[7], 'ArrowDown');
    await fixture.whenStable();
    expect(cells.findIndex((c) => c.tabIndex === 0)).toBe(12);
  });

  it('labels lights and highlights, and takes no input unless interactive', async () => {
    const { cells, presses } = await create({
      interactive: false,
      focus: [1],
      evidence: [2],
      target: 3,
    });
    cells[0].click();
    expect(presses).toEqual([]);
    expect(cells.slice(0, 4).map((c) => c.getAttribute('aria-label'))).toEqual([
      'Row 1, column 1, light on',
      'Row 1, column 2, light off, looked at by the hint',
      'Row 1, column 3, light off, used by the hint',
      'Row 1, column 4, light off, hint target',
    ]);
    expect(cells[0].classList).toContain('on');
    expect(cells[3].classList).toContain('target');
    expect(cells.every((c) => c.tabIndex === -1)).toBe(true);
  });
});
