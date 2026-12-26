import { TestBed } from '@angular/core/testing';
import { Router } from '@angular/router';
import { App } from '../app';
import { appConfig } from '../app.config';

async function open(url: string) {
  TestBed.configureTestingModule({ providers: appConfig.providers });
  const fixture = TestBed.createComponent(App);
  await TestBed.inject(Router).navigateByUrl(url);
  await fixture.whenStable();
  return fixture.nativeElement as HTMLElement;
}

const GUIDES = [
  ['lights-out', 'Lights Out', 'lightsout'],
  ['sudoku', 'Sudoku', 'sudoku'],
  ['takuzu', 'Takuzu', 'takuzu'],
  ['crowns', 'Crowns', 'crowns'],
  ['bridges', 'Bridges', 'bridges'],
  ['mines', 'Mines', 'mines'],
];

describe('Guides', () => {
  it('links to a guide for each puzzle', async () => {
    const page = await open('/guides');

    expect([...page.querySelectorAll('h2 a')].map((a) => a.getAttribute('href'))).toEqual(
      GUIDES.map(([path]) => `/guides/${path}`),
    );
  });

  it.each(GUIDES)('opens /guides/%s by its address', async (path, name, kind) => {
    const page = await open(`/guides/${path}`);

    expect(page.querySelector('h1')?.textContent).toBe(`How to play ${name}`);
    expect(document.title).toBe(`How to play ${name} - Dailygrid`);
    expect(page.querySelectorAll('figure [role=group]').length).toBeGreaterThan(0);
    const links = [...page.querySelectorAll('app-guide-end a')].map((a) => a.getAttribute('href'));
    expect(links).toEqual([`/walkthroughs?puzzle=${kind}`, `/solvers?puzzle=${kind}`, '/guides']);
  });
});
