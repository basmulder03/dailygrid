import { TestBed } from '@angular/core/testing';
import { Router, provideRouter } from '@angular/router';
import { RouterTestingHarness } from '@angular/router/testing';
import registry from '../../../../lib/core/registry.dart' with { loader: 'text' };
import { Engine } from '../engine';
import { FIRST_DATES, Walkthroughs } from './walkthroughs';

const LAYOUT = { size: 5, board: Array(25).fill(0), optimum: 0 };
const WALKTHROUGH = { start: Array(25).fill(0), steps: [] };

describe('Walkthroughs', () => {
  const engine = { daily: vi.fn(), walkthrough: vi.fn() };

  beforeEach(() => {
    vi.useFakeTimers({ toFake: ['Date'] });
    vi.setSystemTime(new Date(2026, 11, 26, 0, 30));
    engine.daily.mockReset().mockResolvedValue(LAYOUT);
    engine.walkthrough.mockReset().mockResolvedValue(WALKTHROUGH);
    TestBed.configureTestingModule({
      providers: [
        provideRouter([{ path: 'walkthroughs', component: Walkthroughs }]),
        { provide: Engine, useValue: engine },
      ],
    });
  });

  afterEach(() => vi.useRealTimers());

  async function open(query = '') {
    const harness = await RouterTestingHarness.create(`/walkthroughs${query}`);
    await harness.fixture.whenStable();
    const page = harness.routeNativeElement!;
    const field = <T extends Element = HTMLSelectElement>(name: string) =>
      page.querySelector(`[name=${name}]`) as unknown as T;
    const change = async (name: string, value: string) => {
      const element = field<HTMLInputElement>(name);
      element.value = value;
      element.dispatchEvent(new Event('change'));
      await harness.fixture.whenStable();
    };
    return { harness, page, field, change };
  }

  it('starts with yesterday, which is as late as the date goes', async () => {
    const { page, field } = await open();
    const date = field<HTMLInputElement>('date');
    expect([date.value, date.min, date.max]).toEqual(['2026-12-25', '2026-12-01', '2026-12-25']);
    expect(engine.walkthrough).toHaveBeenCalledWith('lightsout', '2026-12-25', 'easy');
    expect(engine.daily).toHaveBeenCalledWith('lightsout', '2026-12-25', 'easy');
    expect(page.querySelector('app-walkthrough-player')).not.toBeNull();
  });

  it('takes the choice from the address and writes it back', async () => {
    const { field, change } = await open('?puzzle=crowns&date=2026-12-03&difficulty=hard');
    expect(engine.walkthrough).toHaveBeenLastCalledWith('crowns', '2026-12-03', 'hard');
    expect(field('puzzle').value).toBe('crowns');
    expect(field('difficulty').value).toBe('hard');

    await change('puzzle', 'takuzu');
    expect(TestBed.inject(Router).url).toBe(
      '/walkthroughs?puzzle=takuzu&date=2026-12-03&difficulty=hard',
    );
    expect(engine.walkthrough).toHaveBeenLastCalledWith('takuzu', '2026-12-03', 'hard');
  });

  it.each([
    ['today', '2026-12-26'],
    ['a day to come', '2026-12-27'],
    ['a day before the first', '2026-11-30'],
    ['no day of the calendar', '2026-12-00'],
    ['not a date', 'today'],
  ])('refuses %s', async (_, date) => {
    const { page } = await open(`?date=${date}`);
    expect(page.querySelector('[role=alert]')?.textContent).toContain('no walkthrough');
    expect(page.querySelector('app-walkthrough-player')).toBeNull();
    expect(engine.daily).not.toHaveBeenCalled();
    expect(engine.walkthrough).not.toHaveBeenCalled();
  });

  it('says it is loading, then that it failed, and tries again', async () => {
    let fail = (error: Error): void => void error;
    engine.walkthrough.mockReturnValueOnce(new Promise((_, reject) => (fail = reject)));
    const harness = await RouterTestingHarness.create('/walkthroughs');
    const page = harness.routeNativeElement!;
    expect(page.querySelector('[role=status]')?.textContent?.trim()).toBe('Loading…');

    fail(new Error('broken'));
    await harness.fixture.whenStable();
    expect(page.querySelector('[role=alert]')?.textContent?.trim()).toBe(
      'The walkthrough could not be loaded.',
    );

    page.querySelector<HTMLButtonElement>('button')!.click();
    await harness.fixture.whenStable();
    expect(page.querySelector('app-walkthrough-player')).not.toBeNull();
  });

  it('knows the first day of each puzzle as lib/core does', () => {
    expect(registry).toContain('const CalendarDate launchDate = CalendarDate(2026, 12, 1);');
    for (const [kind, first] of Object.entries(FIRST_DATES)) {
      expect(first).toBe('2026-12-01');
      if (['crowns', 'bridges', 'mines'].includes(kind)) {
        expect(registry).toContain(`const CalendarDate ${kind}ReleaseDate = launchDate;`);
      }
    }
  });
});
