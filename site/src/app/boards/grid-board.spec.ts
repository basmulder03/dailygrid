import { TestBed } from '@angular/core/testing';
import { GridBoard } from './grid-board';

async function create(inputs: Record<string, unknown>) {
  const fixture = TestBed.createComponent(GridBoard);
  const size = inputs['size'] as number;
  const all = { values: Array(size * size).fill(0), ...inputs };
  for (const [name, value] of Object.entries(all)) fixture.componentRef.setInput(name, value);
  await fixture.whenStable();
  const host = fixture.nativeElement as HTMLElement;
  const cells = [...host.querySelectorAll<HTMLButtonElement>('.grid button')];
  return { cells };
}

describe('GridBoard', () => {
  const crowns = { kind: 'crowns', size: 3, regions: [0, 0, 1, 0, 1, 1, 2, 2, 2] };

  it('shows Takuzu digits and marks the givens', async () => {
    const values = [1, 2, 0, 0];
    const { cells } = await create({ kind: 'takuzu', size: 2, values, givens: [1] });
    expect(cells.map((c) => c.textContent!.trim())).toEqual(['0', '1', '', '']);
    expect(cells[0].getAttribute('aria-label')).toBe('Row 1, column 1, 0, given');
    expect(cells[0].classList).toContain('given');
  });

  it('labels highlighted cells', async () => {
    const { cells } = await create({
      ...crowns,
      focus: [1],
      evidence: [2],
      eliminated: [3],
      target: 4,
      crosses: [3],
    });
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
});
