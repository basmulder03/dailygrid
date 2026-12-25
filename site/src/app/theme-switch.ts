import { DOCUMENT } from '@angular/common';
import { Component, inject, signal } from '@angular/core';

type Theme = 'system' | 'light' | 'dark';

const KEY = 'dailygrid.theme';

@Component({
  selector: 'app-theme-switch',
  template: `<fieldset>
    <legend i18n="@@theme.label">Theme</legend>
    @for (option of options; track option.value) {
      <label>
        <input
          type="radio"
          name="theme"
          [value]="option.value"
          [checked]="theme() === option.value"
          (change)="choose(option.value)"
        />
        {{ option.label }}
      </label>
    }
  </fieldset>`,
  styles: `
    fieldset {
      display: flex;
      flex-wrap: wrap;
      margin: 0;
      padding: 0;
      border: 0;
    }
    legend {
      position: absolute;
      clip-path: inset(50%);
    }
    label {
      display: inline-flex;
      align-items: center;
      gap: 0.25rem;
      min-height: 3rem;
      padding: 0 0.75rem;
      border: 1px solid var(--outline);
      cursor: pointer;
    }
    label:first-of-type {
      border-radius: 8px 0 0 8px;
    }
    label:last-of-type {
      border-radius: 0 8px 8px 0;
    }
    label:has(:checked) {
      background: var(--secondary-container);
      color: var(--on-secondary-container);
    }
    input {
      accent-color: var(--primary);
    }
  `,
})
export class ThemeSwitch {
  private readonly root = inject(DOCUMENT).documentElement;
  protected readonly options: { value: Theme; label: string }[] = [
    { value: 'system', label: $localize`:@@theme.system:System` },
    { value: 'light', label: $localize`:@@theme.light:Light` },
    { value: 'dark', label: $localize`:@@theme.dark:Dark` },
  ];
  protected readonly theme = signal<Theme>('system');

  constructor() {
    this.apply(stored());
  }

  protected choose(theme: Theme): void {
    this.apply(theme);
    try {
      localStorage.setItem(KEY, theme);
    } catch {
      // No storage (blocked or full): the choice lasts until the page is left.
    }
  }

  private apply(theme: Theme): void {
    this.theme.set(theme);
    if (theme === 'system') this.root.removeAttribute('data-theme');
    else this.root.setAttribute('data-theme', theme);
  }
}

function stored(): Theme {
  try {
    const value = localStorage.getItem(KEY);
    return value === 'light' || value === 'dark' ? value : 'system';
  } catch {
    return 'system';
  }
}
