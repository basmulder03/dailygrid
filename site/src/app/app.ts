import { Component } from '@angular/core';
import { RouterLink, RouterLinkActive, RouterOutlet } from '@angular/router';

@Component({
  imports: [RouterLink, RouterLinkActive, RouterOutlet],
  selector: 'app-root',
  template: `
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
    <main>
      <router-outlet />
    </main>
  `,
})
export class App {}
