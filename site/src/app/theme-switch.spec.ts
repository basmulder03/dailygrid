import { TestBed } from '@angular/core/testing';
import { ThemeSwitch } from './theme-switch';

describe('ThemeSwitch', () => {
  const root = document.documentElement;

  async function create() {
    const fixture = TestBed.createComponent(ThemeSwitch);
    await fixture.whenStable();
    const radios = [...(fixture.nativeElement as HTMLElement).querySelectorAll('input')];
    return { fixture, radios };
  }

  afterEach(() => {
    vi.restoreAllMocks();
    vi.unstubAllGlobals();
    root.removeAttribute('data-theme');
  });

  it('keeps the choice', async () => {
    const saved = new Map<string, string>();
    vi.stubGlobal('localStorage', {
      getItem: (key: string) => saved.get(key) ?? null,
      setItem: (key: string, value: string) => saved.set(key, value),
    });
    const first = await create();
    expect(first.radios[0].checked).toBe(true);

    first.radios[2].click();
    expect(root.getAttribute('data-theme')).toBe('dark');

    root.removeAttribute('data-theme');
    const second = await create();
    expect(second.radios[2].checked).toBe(true);
    expect(root.getAttribute('data-theme')).toBe('dark');

    second.radios[0].click();
    expect(root.hasAttribute('data-theme')).toBe(false);
  });

  it('works without storage', async () => {
    const fail = () => {
      throw new Error('denied');
    };
    vi.stubGlobal('localStorage', { getItem: fail, setItem: fail });
    const { radios } = await create();

    radios[1].click();
    expect(root.getAttribute('data-theme')).toBe('light');
  });
});
