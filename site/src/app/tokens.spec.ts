import accents from '../../../lib/ui/accents.dart' with { loader: 'text' };
import app from '../../../lib/ui/app.dart' with { loader: 'text' };
import board from '../../../lib/ui/board_colors.dart' with { loader: 'text' };
import css from '../tokens.css' with { loader: 'text' };

/** Token name to its light and dark colour. */
type Tokens = Record<string, [string, string]>;

const COLOR = /Color\(0xFF([0-9A-F]{6})\)/g;
const colors = (text: string) => [...text.matchAll(COLOR)].map((m) => `#${m[1].toLowerCase()}`);
const kebab = (name: string) => name.replace(/[A-Z]/g, (c) => `-${c.toLowerCase()}`);
const between = (text: string, start: string, end: string) => {
  const from = text.indexOf(start);
  expect(from, start).toBeGreaterThanOrEqual(0);
  return text.slice(from, text.indexOf(end, from));
};

function fromDart(): Tokens {
  const tokens: Tokens = {};
  const scheme = (name: string) =>
    Object.fromEntries(
      [
        ...between(app, `const ${name} = ColorScheme(`, '\n);').matchAll(
          /(\w+): (Color\(0xFF\w{6}\))/g,
        ),
      ].map((m) => [kebab(m[1]), colors(m[2])[0]]),
    );
  const light = scheme('_sunnyPaper');
  const dark = scheme('_warmDusk');
  expect(Object.keys(dark)).toEqual(Object.keys(light));
  for (const name of Object.keys(light)) tokens[name] = [light[name], dark[name]];

  for (const m of accents.matchAll(/(\w+)\((Color\(\w+\), Color\(\w+\))\)/g)) {
    tokens[`accent-${kebab(m[1])}`] = colors(m[2]) as [string, string];
  }
  tokens['accent-ink'] = colors(between(accents, 'Color accentInk', ';')) as [string, string];

  for (const m of board.matchAll(/^Color (\w+)\(Brightness brightness\b[^;]*;/gm)) {
    const pair = colors(m[0]);
    if (pair.length === 2) tokens[kebab(m[1])] = pair as [string, string];
  }
  const fills = (name: string) => colors(between(board, `const ${name} = [`, '];'));
  const darkFills = fills('_darkFills');
  fills('_lightFills').forEach((fill, i) => (tokens[`region-fill-${i}`] = [fill, darkFills[i]]));
  tokens['light-off-fill'] = [
    colors(between(board, 'CellLook lightLook', 'foreground'))[0],
    dark['surface-container-highest'],
  ];
  return tokens;
}

const fromCss: Tokens = Object.fromEntries(
  [...css.matchAll(/--([\w-]+): light-dark\((#\w{6}), (#\w{6})\);/g)].map((m) => [
    m[1],
    [m[2], m[3]],
  ]),
);

function luminance(hex: string): number {
  const [r, g, b] = [1, 3, 5].map((i) => {
    const v = parseInt(hex.slice(i, i + 2), 16) / 255;
    return v <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4;
  });
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

function contrast(a: string, b: string): number {
  const [low, high] = [luminance(a), luminance(b)].sort((x, y) => x - y);
  return (high + 0.05) / (low + 0.05);
}

const fillNumbers = [0, 1, 2, 3, 4, 5, 6, 7];
const accentNames = ['sudoku', 'takuzu', 'crowns', 'mines', 'bridges', 'lights-out'];

// Text and the backgrounds it is put on.
const pairs: [string, string[]][] = [
  ['on-surface', ['surface', 'surface-container-low']],
  ['on-surface-variant', ['surface', 'surface-container-low']],
  ['primary', ['surface', 'surface-container-low']],
  ['on-primary', ['primary']],
  ['on-primary-container', ['primary-container']],
  ['on-secondary-container', ['secondary-container']],
  ['on-tertiary-container', ['tertiary-container']],
  ['on-error-container', ['error-container']],
  ['accent-ink', accentNames.map((name) => `accent-${name}`)],
  ['hint-ink', ['hint-focus-fill', 'hint-evidence-fill']],
  ['region-ink', fillNumbers.map((i) => `region-fill-${i}`)],
  ['region-muted', fillNumbers.map((i) => `region-fill-${i}`)],
];

describe('theme tokens', () => {
  it('are the colours of the app', () => {
    expect(fromCss).toEqual(fromDart());
  });

  it.each(pairs)('%s text reaches WCAG AA in both themes', (ink, backgrounds) => {
    for (const background of backgrounds) {
      for (const theme of [0, 1]) {
        expect(
          contrast(fromCss[ink][theme], fromCss[background][theme]),
          `${ink} on ${background}, ${theme ? 'dark' : 'light'}`,
        ).toBeGreaterThanOrEqual(4.5);
      }
    }
  });
});
