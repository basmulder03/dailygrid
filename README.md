# Dailygrid

Daily puzzles, generated on the device from a seed and a difficulty. Flutter; Android first, iOS later.

## Decisions

- Puzzles: Lights Out, Sudoku, Takuzu. Each implements `generate(seed, difficulty)`, `validate`, `solve`, `simulateRival`.
- Seed = date + puzzle + difficulty + generator version, with our own PRNG. A published day never changes:
  a new generator version applies only from a later date and old versions stay in the app.
- Every day unlocks each puzzle in easy, medium and hard, at local midnight. Past days stay playable back to a
  fixed launch date. Streaks count only same-day solves. Changing the device clock is not prevented.
- Difficulty comes from the solver, not just size or clue count. Logic puzzles have exactly one solution.
- Scoreboard rivals are simulated, seeded the same way, and clearly labelled as rivals, never as real people.
  Their times come from solution steps with human-like costs, a skill level and seeded noise.
- Score: moves and time where an optimum exists (Lights Out); otherwise time, mistakes and hints.
- Offline, no server. Clean, modern look.
- Application ID: `io.github.basmulder03.dailygrid`
