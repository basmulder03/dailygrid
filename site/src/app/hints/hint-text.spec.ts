import fixture from './hint-text.fixture.json';
import { Hint } from '../engine';
import { HintText } from './hint-text';

describe('HintText', () => {
  it('says what the app says, for every hint of the fixture', () => {
    const text = new HintText();
    expect(fixture.length).toBeGreaterThan(0);
    for (const { source, hint, title, body } of fixture) {
      expect(text.words(hint as unknown as Hint), source).toEqual({ title, body });
    }
  });

  for (const [puzzle, value, start] of [
    ['takuzu', 2, 'The 1 in row 3, column 2 '],
    ['crowns', 1, 'The crown in row 3, column 2 '],
  ] as const) {
    it(`names a wrong ${puzzle} entry as the board shows it`, () => {
      const hint = { technique: 'conflict', cell: 13, value, args: { size: 6, puzzle } };
      const { body } = new HintText().words(hint as unknown as Hint);
      expect(body.startsWith(start), body).toBe(true);
    });
  }
});
