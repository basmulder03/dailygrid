// Picks a past puzzle from the query parameters, loads it from the engine and plays it.
import { Component, computed, inject, resource } from '@angular/core';
import { toSignal } from '@angular/core/rxjs-interop';
import { ActivatedRoute, Router } from '@angular/router';
import { Difficulty, Engine, Kind } from '../engine';
import { Loaded, WalkthroughPlayer } from './walkthrough-player';

/** `firstDate` of each kind in lib/core; the engine refuses earlier days itself. */
export const FIRST_DATES: Record<Kind, string> = {
  lightsout: '2026-12-01',
  sudoku: '2026-12-01',
  takuzu: '2026-12-01',
  crowns: '2026-12-01',
  bridges: '2026-12-01',
  mines: '2026-12-01',
};

/** The local calendar day of `date` as `YYYY-MM-DD`. */
function isoDay(date: Date): string {
  const two = (n: number) => String(n).padStart(2, '0');
  return `${date.getFullYear()}-${two(date.getMonth() + 1)}-${two(date.getDate())}`;
}

@Component({
  selector: 'app-walkthroughs',
  imports: [WalkthroughPlayer],
  template: `<h1 i18n="@@walkthroughs.heading">Walkthroughs</h1>
    <form (submit)="$event.preventDefault()">
      <label>
        <ng-container i18n="@@picker.puzzle">Puzzle</ng-container>
        <select name="puzzle" (change)="pick({ puzzle: $any($event.target).value })">
          @for (option of puzzles; track option.id) {
            <option [value]="option.id" [selected]="option.id === puzzle()">
              {{ option.name }}
            </option>
          }
        </select>
      </label>
      <label>
        <ng-container i18n="@@picker.date">Date</ng-container>
        <input
          type="date"
          name="date"
          [min]="first()"
          [max]="yesterday()"
          [value]="date()"
          (change)="pick({ date: $any($event.target).value })"
        />
      </label>
      <label>
        <ng-container i18n="@@picker.difficulty">Difficulty</ng-container>
        <select name="difficulty" (change)="pick({ difficulty: $any($event.target).value })">
          @for (option of difficulties; track option.id) {
            <option [value]="option.id" [selected]="option.id === difficulty()">
              {{ option.name }}
            </option>
          }
        </select>
      </label>
    </form>
    @if (!available()) {
      <p role="alert" i18n="@@walkthroughs.unavailable">
        That day has no walkthrough. Pick a day from
        {{
          first() // i18n(ph="first")
        }}
        to
        {{
          yesterday()  // i18n(ph="last")
        }}.
      </p>
    } @else if (loaded.error()) {
      <p role="alert" i18n="@@walkthroughs.failed">The walkthrough could not be loaded.</p>
      <button type="button" (click)="loaded.reload()" i18n="@@action.tryAgain">Try again</button>
    } @else if (loaded.isLoading()) {
      <p role="status" i18n="@@walkthroughs.loading">Loading…</p>
    } @else if (loaded.hasValue()) {
      <app-walkthrough-player [puzzle]="loaded.value()" />
    }`,
  styles: `
    form {
      display: flex;
      flex-wrap: wrap;
      gap: 0.5rem 1rem;
      margin-bottom: 1rem;
    }
    label {
      display: grid;
    }
    select,
    input,
    button {
      min-height: 3rem;
      padding: 0 0.75rem;
      border: 1px solid var(--outline);
      border-radius: 8px;
      background: var(--surface);
      color: var(--on-surface);
      font: inherit;
    }
  `,
})
export class Walkthroughs {
  private readonly engine = inject(Engine);
  private readonly router = inject(Router);
  private readonly route = inject(ActivatedRoute);
  private readonly params = toSignal(this.route.queryParamMap, { requireSync: true });

  // In the order of the home page.
  protected readonly puzzles: { id: Kind; name: string }[] = [
    { id: 'lightsout', name: $localize`:@@puzzle.lightsOut.name:Lights Out` },
    { id: 'sudoku', name: $localize`:@@puzzle.sudoku.name:Sudoku` },
    { id: 'takuzu', name: $localize`:@@puzzle.takuzu.name:Takuzu` },
    { id: 'crowns', name: $localize`:@@puzzle.crowns.name:Crowns` },
    { id: 'bridges', name: $localize`:@@puzzle.bridges.name:Bridges` },
    { id: 'mines', name: $localize`:@@puzzle.mines.name:Mines` },
  ];
  protected readonly difficulties: { id: Difficulty; name: string }[] = [
    { id: 'easy', name: $localize`:@@difficulty.easy:Easy` },
    { id: 'medium', name: $localize`:@@difficulty.medium:Medium` },
    { id: 'hard', name: $localize`:@@difficulty.hard:Hard` },
  ];

  protected readonly puzzle = computed(() => this.choice('puzzle', this.puzzles));
  protected readonly difficulty = computed(() => this.choice('difficulty', this.difficulties));
  protected readonly first = computed(() => FIRST_DATES[this.puzzle()]);
  /** Read again with every change of the address, so a page left open moves past midnight. */
  protected readonly yesterday = computed(() => {
    this.params();
    const day = new Date();
    day.setDate(day.getDate() - 1);
    return isoDay(day);
  });
  protected readonly date = computed(() => this.params().get('date') ?? this.yesterday());
  /** A real day, written one way, that is over: today and later are never asked for. */
  protected readonly available = computed(() => {
    const date = this.date();
    return (
      isoDay(new Date(`${date}T12:00`)) === date && date >= this.first() && date <= this.yesterday()
    );
  });

  private readonly request = computed(() =>
    this.available()
      ? { kind: this.puzzle(), date: this.date(), difficulty: this.difficulty() }
      : undefined,
  );

  protected readonly loaded = resource({
    params: () => this.request(),
    loader: async ({ params: { kind, date, difficulty } }) => {
      const [layout, walkthrough] = await Promise.all([
        this.engine.daily(kind, date, difficulty),
        this.engine.walkthrough(kind, date, difficulty),
      ]);
      return { kind, layout, walkthrough } as Loaded;
    },
  });

  /** The option a query parameter names, or the first. */
  private choice<T extends string>(name: string, options: { id: T }[]): T {
    const value = this.params().get(name);
    return (options.find((option) => option.id === value) ?? options[0]).id;
  }

  /** Puts the whole choice in the address, so that it can be linked to. */
  protected pick(change: { puzzle?: string; date?: string; difficulty?: string }): void {
    // A date still being typed is empty.
    if (change.date === '') return;
    void this.router.navigate([], {
      relativeTo: this.route,
      replaceUrl: true,
      queryParams: {
        puzzle: this.puzzle(),
        date: this.date(),
        difficulty: this.difficulty(),
        ...change,
      },
    });
  }
}
