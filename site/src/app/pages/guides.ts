import { Component } from '@angular/core';
import { RouterLink } from '@angular/router';

@Component({
  selector: 'app-guides',
  imports: [RouterLink],
  template: `<h1 i18n="@@guides.heading">Guides</h1>
    <p i18n="@@guides.intro">Rules, controls and solving techniques for each puzzle.</p>
    <ul>
      @for (guide of guides; track guide.path) {
        <li [style.border-inline-start-color]="'var(--accent-' + guide.path + ')'">
          <h2>
            <a [routerLink]="['/guides', guide.path]">{{ guide.name }}</a>
          </h2>
          <p>{{ guide.goal }}</p>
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
    h2 a {
      display: inline-flex;
      align-items: center;
      min-height: 3rem;
    }
    li p {
      margin: 0;
      color: var(--on-surface-variant);
    }
  `,
})
export class Guides {
  // In the order of the home page.
  protected readonly guides = [
    {
      path: 'lights-out',
      name: $localize`:@@puzzle.lightsOut.name:Lights Out`,
      goal: $localize`:@@puzzle.lightsOut.goal:Turn every light off.`,
    },
    {
      path: 'sudoku',
      name: $localize`:@@puzzle.sudoku.name:Sudoku`,
      goal: $localize`:@@puzzle.sudoku.goal:Fill every row, column and box with 1 to 9.`,
    },
    {
      path: 'takuzu',
      name: $localize`:@@puzzle.takuzu.name:Takuzu`,
      goal: $localize`:@@puzzle.takuzu.goal:Fill the grid with 0s and 1s.`,
    },
    {
      path: 'crowns',
      name: $localize`:@@puzzle.crowns.name:Crowns`,
      goal: $localize`:@@puzzle.crowns.goal:Place one crown in every row, column and region.`,
    },
    {
      path: 'bridges',
      name: $localize`:@@puzzle.bridges.name:Bridges`,
      goal: $localize`:@@puzzle.bridges.goal:Join all the islands with the bridges their numbers ask.`,
    },
    {
      path: 'mines',
      name: $localize`:@@puzzle.mines.name:Mines`,
      goal: $localize`:@@puzzle.mines.goal:Open every cell that has no mine.`,
    },
  ];
}
