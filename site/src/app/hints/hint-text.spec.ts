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
});
