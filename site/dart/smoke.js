// Loads the built engine in node as a worker would and asks it for two days.
const assert = require('node:assert');

const answers = [];
globalThis.self = globalThis;
globalThis.postMessage = (answer) => answers.push(answer);
require('../public/engine.js');

const ask = { op: 'daily', kind: 'sudoku', difficulty: 'easy' };
self.onmessage({ data: { ...ask, id: 1, date: '2026-12-01' } });
// A request cannot bring its own clock.
self.onmessage({ data: { ...ask, id: 2, date: '9999-01-01', today: '9999-02-01' } });

assert.strictEqual(answers[0].id, 1);
assert.strictEqual(answers[0].ok.givens.length, 81);
assert.strictEqual(answers[1].id, 2);
assert.match(answers[1].error, /not available/);

// A typed-in puzzle, to check the search as JavaScript.
const input = { givens: Array(81).fill(0) };
self.onmessage({ data: { id: 3, op: 'solve', kind: 'sudoku', input } });
assert.strictEqual(answers[2].ok.status, 'multiple');
assert.ok(answers[2].ok.solution.every((v) => v >= 1 && v <= 9));
