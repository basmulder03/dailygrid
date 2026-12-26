import { Routes } from '@angular/router';

export const routes: Routes = [
  {
    path: '',
    pathMatch: 'full',
    title: $localize`:@@title.home:Dailygrid`,
    loadComponent: () => import('./pages/home').then((m) => m.Home),
  },
  {
    path: 'guides',
    title: $localize`:@@title.guides:Guides - Dailygrid`,
    loadComponent: () => import('./pages/guides').then((m) => m.Guides),
  },
  {
    path: 'guides/lights-out',
    title: $localize`:@@title.guide.lightsOut:How to play Lights Out - Dailygrid`,
    loadComponent: () => import('./pages/guides/lights-out').then((m) => m.LightsOutGuide),
  },
  {
    path: 'guides/sudoku',
    title: $localize`:@@title.guide.sudoku:How to play Sudoku - Dailygrid`,
    loadComponent: () => import('./pages/guides/sudoku').then((m) => m.SudokuGuide),
  },
  {
    path: 'guides/takuzu',
    title: $localize`:@@title.guide.takuzu:How to play Takuzu - Dailygrid`,
    loadComponent: () => import('./pages/guides/takuzu').then((m) => m.TakuzuGuide),
  },
  {
    path: 'guides/crowns',
    title: $localize`:@@title.guide.crowns:How to play Crowns - Dailygrid`,
    loadComponent: () => import('./pages/guides/crowns').then((m) => m.CrownsGuide),
  },
  {
    path: 'guides/bridges',
    title: $localize`:@@title.guide.bridges:How to play Bridges - Dailygrid`,
    loadComponent: () => import('./pages/guides/bridges').then((m) => m.BridgesGuide),
  },
  {
    path: 'guides/mines',
    title: $localize`:@@title.guide.mines:How to play Mines - Dailygrid`,
    loadComponent: () => import('./pages/guides/mines').then((m) => m.MinesGuide),
  },
  {
    path: 'solvers',
    title: $localize`:@@title.solvers:Solvers - Dailygrid`,
    loadComponent: () => import('./pages/solvers').then((m) => m.Solvers),
  },
  {
    path: 'walkthroughs',
    title: $localize`:@@title.walkthroughs:Walkthroughs - Dailygrid`,
    loadComponent: () => import('./pages/walkthroughs').then((m) => m.Walkthroughs),
  },
  { path: '**', redirectTo: '' },
];
