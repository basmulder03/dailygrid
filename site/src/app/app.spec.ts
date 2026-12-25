import { TestBed } from '@angular/core/testing';
import { Router } from '@angular/router';
import { App } from './app';
import { appConfig } from './app.config';

describe('App', () => {
  it.each([
    ['/', 'Dailygrid', 'Dailygrid'],
    ['/guides', 'Guides', 'Guides - Dailygrid'],
    ['/solvers', 'Solvers', 'Solvers - Dailygrid'],
    ['/walkthroughs', 'Walkthroughs', 'Walkthroughs - Dailygrid'],
    ['/nowhere', 'Dailygrid', 'Dailygrid'],
  ])('shows the page at %s', async (url, heading, title) => {
    TestBed.configureTestingModule({ providers: appConfig.providers });
    const fixture = TestBed.createComponent(App);

    await TestBed.inject(Router).navigateByUrl(url);
    await fixture.whenStable();

    const page = fixture.nativeElement as HTMLElement;
    expect(page.querySelector('h1')?.textContent).toBe(heading);
    expect(document.title).toBe(title);
  });

  it('lists the six puzzles under the shell', async () => {
    TestBed.configureTestingModule({ providers: appConfig.providers });
    const fixture = TestBed.createComponent(App);

    await TestBed.inject(Router).navigateByUrl('/');
    await fixture.whenStable();

    const page = fixture.nativeElement as HTMLElement;
    expect([...page.querySelectorAll('h2')].map((h) => h.textContent)).toEqual([
      'Lights Out',
      'Sudoku',
      'Takuzu',
      'Crowns',
      'Bridges',
      'Mines',
    ]);
    expect(page.querySelector('footer a')?.getAttribute('href')).toBe(
      'https://github.com/basmulder03/dailygrid',
    );
  });
});
