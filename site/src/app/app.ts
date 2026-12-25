import { Component } from '@angular/core';
import { RouterLink, RouterLinkActive, RouterOutlet } from '@angular/router';
import { ThemeSwitch } from './theme-switch';

@Component({
  imports: [RouterLink, RouterLinkActive, RouterOutlet, ThemeSwitch],
  selector: 'app-root',
  template: `
    <header>
      <span class="brand" i18n="@@app.name">Dailygrid</span>
      <nav aria-label="Main" i18n-aria-label="@@nav.label">
        <a
          routerLink="/"
          routerLinkActive
          ariaCurrentWhenActive="page"
          [routerLinkActiveOptions]="{ exact: true }"
          i18n="@@nav.home"
          >Home</a
        >
        <a routerLink="/guides" routerLinkActive ariaCurrentWhenActive="page" i18n="@@nav.guides"
          >Guides</a
        >
        <a routerLink="/solvers" routerLinkActive ariaCurrentWhenActive="page" i18n="@@nav.solvers"
          >Solvers</a
        >
        <a
          routerLink="/walkthroughs"
          routerLinkActive
          ariaCurrentWhenActive="page"
          i18n="@@nav.walkthroughs"
          >Walkthroughs</a
        >
      </nav>
      <app-theme-switch />
    </header>
    <main>
      <router-outlet />
    </main>
    <footer>
      <a href="https://github.com/basmulder03/dailygrid" i18n="@@footer.source">Source on GitHub</a>
      <a href="OFL.txt" i18n="@@footer.fontLicence">Nunito font licence</a>
    </footer>
  `,
})
export class App {}
