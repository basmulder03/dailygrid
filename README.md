# Dailygrid

Daily puzzles, generated on the device from a seed and a difficulty. Flutter; Android first, iOS later.

## Decisions

- Puzzles: Lights Out, Sudoku, Takuzu. Each implements `generate(seed, difficulty)`, `validate`, `solve`, `simulateRival`.
- Seed = date + puzzle + difficulty + generator version, with our own PRNG. A published day never changes:
  a new generator version applies only from a later date and old versions stay in the app.
- Every day unlocks each puzzle at local midnight. Per puzzle type and day, easy is always open, solving easy
  opens medium and solving medium opens hard. Shortcut: if each of the last 5 hard solves of that type beat at
  least half of the rivals without hints, all three difficulties are open at once; when they no longer do, the
  normal order returns, but anything already solved stays open. Past days stay playable back to a
  fixed launch date. Streaks count only same-day solves. Changing the device clock is not prevented.
- Difficulty comes from the solver, not just size or clue count. Logic puzzles have exactly one solution.
- Scoreboard rivals are simulated, seeded the same way, and clearly labelled as rivals, never as real people.
  Their times come from solution steps with human-like costs, a skill level and seeded noise.
- Score: moves and time where an optimum exists (Lights Out); otherwise time, mistakes and hints.
- Offline, no server. Clean, modern look.
- Application ID: `io.github.basmulder03.dailygrid`

## Status

Lights Out, Sudoku and Takuzu are playable.

### Lights Out

- Optimum per difficulty: easy 4-6, medium 8-10, hard 12-14.
- Undo counts as a move. Restart resets the board but keeps time and moves.
- The first solve of a puzzle is its result; replays do not change it.
- The scoreboard ranks by moves, then time.

### Sudoku

- Easy needs only singles and has at least 36 givens; medium also needs pointing, claiming or pairs; hard also needs triples, X-Wing or
  XY-Wing. A puzzle is rated by the hardest technique a solver that never guesses needs.
- A mistake is an entry that differs from the solution. The same digit in the same cell counts once. It stays
  marked while it is there. Pencil notes never count.
- A hint fills the next cell the logic solver would fill (ignoring wrong entries), names the technique, counts
  one and locks the cell.
- Undo and restart never lower time, mistakes or hints. Restart clears entries and notes and keeps hinted cells.
  A replay starts fresh; the first result stays.
- The scoreboard ranks by time plus 20 s per mistake and 60 s per hint.
- If generating runs out of attempts, a checked puzzle from a small bank is used, transformed by the seed.

### Takuzu

- Easy is 6x6 and needs only pairs and sandwiches; medium is 8x8 and also needs count balance; hard is 10x10
  and also needs unique rows or columns, or one-step balance elimination.
- Tapping a cell only selects it; a symbol is entered with the 0 or 1 key. There is no cycling, so no symbol
  is entered, or counted, by passing through it.
- Mistakes, hints, undo, restart, replay, ranking and the fallback bank work as in Sudoku. No pencil notes.

### Solved puzzles

- Opening a puzzle that already has a result shows it read-only: the finished board, the stored result and the
  scoreboard as it was, marked "Solved · read only". No input, timer, hints or settings, and nothing is written
  (no result, saved game, helper setting or puzzle cache). Playing it again is only offered right after solving it.

### Pregeneration

- Sudoku and Takuzu are made in a background isolate, never on the UI thread, while the app is open: today's
  missing puzzles first (the one opened last first), then tomorrow's, then the selected past day. Opening a
  puzzle that is not ready makes it at once and the queue waits.
- Made puzzles are cached on the device (`puzzle1|...` keys, last 7 days to tomorrow); an entry is checked
  on reading and dropped if it is not exactly what generating gives.

## Commands

Only Docker is needed; the toolchain is in the `Dockerfile`. The first run downloads several GB.

    tool/dev.sh analyze   # format check and static analysis
    tool/dev.sh test      # unit and widget tests
    tool/dev.sh apk       # debug APK
    tool/dev.sh shell     # shell with flutter on the PATH

## Install the APK

`tool/dev.sh apk` writes `build/app/outputs/flutter-apk/app-debug.apk`.

- Over USB, with USB debugging on: `adb install -r build/app/outputs/flutter-apk/app-debug.apk`
- Without adb: copy the file to the phone, open it, and allow installing from that source.

The debug signing key lives in the `dailygrid-android` Docker volume, so later builds on the same
machine update the installed app. An APK signed with another key needs the old app uninstalled first,
which deletes its progress. Removing that volume creates a new key.

iOS has a project (`ios/`) with the same bundle id; building it needs macOS and Xcode.
