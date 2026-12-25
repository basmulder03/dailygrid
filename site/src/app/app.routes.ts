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
