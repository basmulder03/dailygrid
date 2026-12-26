import { TestBed } from '@angular/core/testing';
import { Hint } from '../engine';
import { Loaded, WalkthroughPlayer } from './walkthrough-player';

const hint = (cell: number, extra: Partial<Hint> = {}): Hint => ({
  technique: null,
  cell,
  value: 1,
  focus: [],
  evidence: [],
  eliminated: [],
  args: {},
  ...extra,
});

const lights = (on: number[]) => Array.from({ length: 25 }, (_, i) => (on.includes(i) ? 1 : 0));

const LIGHTS: Loaded = {
  kind: 'lightsout',
  layout: { size: 5, board: lights([0]), optimum: 2 },
  walkthrough: {
    start: lights([0]),
    steps: [
      { hint: hint(6), board: lights([1]) },
      { hint: hint(12), board: lights([]) },
    ],
  },
};

describe('WalkthroughPlayer', () => {
  beforeEach(() => vi.useFakeTimers());
  afterEach(() => {
    vi.useRealTimers();
    vi.unstubAllGlobals();
  });

  async function show(puzzle: Loaded) {
    const fixture = TestBed.createComponent(WalkthroughPlayer);
    fixture.componentRef.setInput('puzzle', puzzle);
    const element = fixture.nativeElement as HTMLElement;
    const wait = async (ms = 0) => {
      await vi.advanceTimersByTimeAsync(ms);
      fixture.detectChanges();
    };
    await wait();
    const text = (selector: string) => element.querySelector(selector)?.textContent?.trim();
    const button = (name: string) =>
      [...element.querySelectorAll<HTMLButtonElement>('.controls button')].find(
        (b) => b.textContent?.trim() === name,
      )!;
    const press = async (name: string) => {
      button(name).click();
      await wait();
    };
    return { element, wait, text, press, button };
  }

  it('plays by itself to the solved board, and again from the start', async () => {
    const page = await show(LIGHTS);
    expect(page.text('.progress')).toBe('Step 1 of 2');
    expect(page.text('h2')).toBe('Shortest way');
    expect(page.text('h2 + p')).toBe(
      'Press the light in row 2, column 2. It is part of a shortest way to finish from this board.',
    );
    expect(page.element.querySelectorAll('.grid button')[6].classList).toContain('target');

    await page.wait(20_000);
    await page.wait(20_000);
    expect(page.text('.progress')).toBe('Solved!');
    expect(page.element.querySelectorAll('.on, .target').length).toBe(0);

    await page.press('Play');
    expect(page.text('.progress')).toBe('Step 1 of 2');
    expect(page.button('Pause')).toBeDefined();
  });

  it('steps with the buttons and the slider, which stop the playing', async () => {
    const page = await show(LIGHTS);
    expect(page.button('Previous').disabled).toBe(true);
    await page.press('Next');
    expect(page.text('.progress')).toBe('Step 2 of 2');
    await page.wait(60_000);
    expect(page.text('.progress')).toBe('Step 2 of 2');
    await page.press('Previous');
    expect(page.text('.progress')).toBe('Step 1 of 2');

    const slider = page.element.querySelector<HTMLInputElement>('input[type=range]')!;
    slider.value = '2';
    slider.dispatchEvent(new Event('input'));
    await page.wait();
    expect(page.text('.progress')).toBe('Solved!');
    expect(page.button('Next').disabled).toBe(true);
  });

  it('plays faster at a higher speed', async () => {
    const page = await show(LIGHTS);
    const speed = page.element.querySelector('select')!;
    speed.value = '2';
    speed.dispatchEvent(new Event('change'));
    await page.wait();
    await page.wait(3_000);
    expect(page.text('.progress')).toBe('Step 2 of 2');
  });

  it('does not play by itself with reduced motion', async () => {
    vi.stubGlobal('matchMedia', () => ({ matches: true }));
    const page = await show(LIGHTS);
    await page.wait(60_000);
    expect(page.text('.progress')).toBe('Step 1 of 2');
    await page.press('Play');
    await page.wait(6_000);
    expect(page.text('.progress')).toBe('Step 2 of 2');
  });

  it.each<[string, Loaded]>([
    [
      'app-grid-board',
      {
        kind: 'crowns',
        layout: { size: 2, regions: [0, 0, 1, 1] },
        walkthrough: { start: [0, 0, 0, 0], steps: [] },
      },
    ],
    [
      'app-mines-board',
      {
        kind: 'mines',
        layout: { width: 2, height: 2, mines: 1, start: 0, view: [1, -1, -1, -1] },
        walkthrough: { start: { view: [1, -1, -1, -1], flags: [] }, steps: [] },
      },
    ],
    [
      'app-bridges-board',
      {
        kind: 'bridges',
        layout: { size: 3, islands: [0, 2], numbers: [1, 1], edges: [[0, 1]], crossing: [[]] },
        walkthrough: { start: [0], steps: [] },
      },
    ],
  ])('shows %s for its kind', async (selector, puzzle) => {
    const page = await show(puzzle);
    expect(page.element.querySelector(selector)).not.toBeNull();
    expect(page.text('.progress')).toBe('Solved!');
  });
});
