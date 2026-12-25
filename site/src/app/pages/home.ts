import { Component } from '@angular/core';

@Component({
  selector: 'app-home',
  template: `<h1 i18n="@@home.heading">Dailygrid</h1>
    <p i18n="@@home.intro">Daily puzzles, generated on the device.</p>
    <ul>
      @for (puzzle of puzzles; track puzzle.id) {
        <li [style.border-inline-start-color]="'var(--accent-' + puzzle.id + ')'">
          <h2>{{ puzzle.name }}</h2>
          <p>{{ puzzle.goal }}</p>
        </li>
      }
    </ul>`,
  styles: `
    ul {
      display: grid;
      grid-template-columns: repeat(auto-fill, minmax(min(100%, 16rem), 1fr));
      gap: 0.5rem;
      padding: 0;
      list-style: none;
    }
    li {
      padding: 0.5rem 1rem;
      border-inline-start: 8px solid;
      border-radius: 12px;
      background: var(--surface-container-low);
    }
    h2 {
      margin: 0;
      font-size: 1.25rem;
    }
    li p {
      margin: 0;
      color: var(--on-surface-variant);
    }
  `,
})
export class Home {
  // In the order of the app's home screen (lib/ui/puzzles.dart).
  protected readonly puzzles = [
    {
      id: 'lights-out',
      name: $localize`:@@puzzle.lightsOut.name:Lights Out`,
      goal: $localize`:@@puzzle.lightsOut.goal:Turn every light off.`,
    },
    {
      id: 'sudoku',
      name: $localize`:@@puzzle.sudoku.name:Sudoku`,
      goal: $localize`:@@puzzle.sudoku.goal:Fill every row, column and box with 1 to 9.`,
    },
    {
      id: 'takuzu',
      name: $localize`:@@puzzle.takuzu.name:Takuzu`,
      goal: $localize`:@@puzzle.takuzu.goal:Fill the grid with 0s and 1s.`,
    },
    {
      id: 'crowns',
      name: $localize`:@@puzzle.crowns.name:Crowns`,
      goal: $localize`:@@puzzle.crowns.goal:Place one crown in every row, column and region.`,
    },
    {
      id: 'bridges',
      name: $localize`:@@puzzle.bridges.name:Bridges`,
      goal: $localize`:@@puzzle.bridges.goal:Join all the islands with the bridges their numbers ask.`,
    },
    {
      id: 'mines',
      name: $localize`:@@puzzle.mines.name:Mines`,
      goal: $localize`:@@puzzle.mines.goal:Open every cell that has no mine.`,
    },
  ];
}
