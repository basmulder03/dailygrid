# Dailygrid

Daily puzzles, generated on the device from a seed and a difficulty. Flutter; Android first, iOS later.

## Decisions

- Puzzles: Lights Out, Sudoku, Takuzu, Crowns, Bridges, Mines. Each implements `generate(seed, difficulty)`, `validate`, `solve`, `simulateRival`.
- Puzzle contract, hints: every puzzle kind says `explainsHints`, and a kind with hints must explain them: its rules
  implement `ExplainsHints` (`lib/core/hint.dart`) and the explanation is worked out in its own file
  (`<puzzle>_explain.dart`), never inside a frozen solver. This holds for every future puzzle, such as Bridges and
  Mines, from its first release. The Lights Out hint names a light of a shortest solution and claims no deduction.
- Seed = date + puzzle + difficulty + generator version, with our own PRNG. A published day never changes:
  a new generator version applies only from a later date and old versions stay in the app.
- Every day unlocks each puzzle at local midnight. Per puzzle type and day, easy is always open, solving easy
  opens medium and solving medium opens hard. Shortcut: if each of the last 5 hard solves of that type beat at
  least half of the rivals without hints, all three difficulties are open at once; when they no longer do, the
  normal order returns, but anything already solved stays open. Past days stay playable back to a
  fixed launch date (a puzzle added later, Crowns, Bridges or Mines, only from its own release date). Streaks count only same-day solves. Changing the device clock is not prevented.
- Difficulty comes from the solver, not just size or clue count. Logic puzzles have exactly one solution.
- Scoreboard rivals are simulated, seeded the same way, and clearly labelled as rivals, never as real people.
  Their times come from solution steps with human-like costs, a skill level and seeded noise.
- Score: moves and time where an optimum exists (Lights Out); otherwise time, mistakes and hints.
- Offline, no server. Clean, modern look. Font: Nunito (variable, in `assets/fonts/`, SIL Open Font Licence 1.1, `OFL.txt`, registered in `LicenseRegistry` and shipped with the app; there is no licence page).
- Application ID: `io.github.basmulder03.dailygrid`

## Status

Lights Out, Sudoku, Takuzu, Crowns, Bridges and Mines are playable.

### Lights Out

- Optimum per difficulty: easy 4-6, medium 8-10, hard 12-14.
- Undo counts as a move. Restart resets the board but keeps time and moves.
- The first solve of a puzzle is its result; replays do not change it.
- The scoreboard ranks by moves, then time.
- Hint marks one light of a shortest solution from the current board; 'Fill it in' taps it (a normal move, which
  undo takes back) and Close leaves the board. The timer stands still while the panel is open.
- Each shown hint adds 2 moves to the move count, filled in or not; there is no time penalty. Undo and restart keep
  them, a replay starts fresh, and a hinted solve counts as one with hints for the unlock shortcut.

### Sudoku

- Easy needs only singles and has at least 36 givens; medium also needs pointing, claiming or pairs; hard also needs triples, X-Wing or
  XY-Wing. A puzzle is rated by the hardest technique a solver that never guesses needs.
- A mistake is an entry that repeats a digit in its row, column or box. It is marked and counted, once per cell
  and digit, only if it still repeats about 2.5 s later or on moving to another cell. It stays marked while it
  repeats. An entry that merely differs from the solution is neither marked nor counted. Pencil notes never count.
- The wait (Sudoku, Takuzu, Crowns and Bridges) starts again with every change to the cell or line. Until it ends
  nothing marks that change: no mistake, no helper's conflict or three-in-a-row mark, no red count or island. Undo or
  restart takes a change back uncounted only within 1 s of it; after that the mistake is counted first. Leaving the
  screen, a hint and a reload count it at once.
- Explained hints: Hint shows why the next cell can be filled in, then fills it in on request. The cell and value are
  the logic solver's (ignoring nothing: a wrong entry comes first); the panel under the board names the technique
  and one or two sentences, and the cells that matter are highlighted (the looked-at row, column, box or region
  lighter, the cells whose contents are used heavier) with the target cell selected. For an elimination hint (a pattern
  that only rules options out) the selected cell is not decided by the named technique: it is where the solver's chain
  of steps ends up, and 'Fill it in' places that cell's value, so the text says the pattern only rules options out. The simplest technique that
  proves the cell is the one told (a naked or hidden single before anything harder). 'Fill it in' places the value
  and locks the cell; Close hides the panel and fills nothing. The hint counts one when it is shown, whichever
  is chosen, and the timer stands still while the panel is open. If the board holds a wrong entry, the hint points
  at it and explains the conflict ('Got it' closes it) and never overwrites it; it still counts. The panel
  replaces the keys in their space, so nothing around it moves or wraps (360 dp, 2x text). Takuzu and Crowns,
  which have no keys, keep that space for it. Explanations are
  structured data (technique id, cells, values) turned into English in `lib/ui/hint_text.dart`, so they can be
  translated later. Text and highlights meet WCAG AA in light and dark, and the panel is read by screen readers.
- Undo and restart never lower time, mistakes or hints. Restart clears entries and notes and keeps hinted cells.
  A replay starts fresh; the first result stays.
- The scoreboard ranks by time plus 20 s per mistake and 60 s per hint.
- If generating runs out of attempts, a checked puzzle from a small bank is used, transformed by the seed.

### Takuzu

- Easy is 6x6 and needs only pairs and sandwiches; medium is 8x8 and also needs count balance; hard is 10x10
  and also needs unique rows or columns, or one-step balance elimination.
- Tapping a cell selects it and cycles it: empty, 0, 1, empty. Each tap is one move and one undo step. Given and
  hinted cells do not change, nor does anything while a hint is open. Tapping is the only input: no number or erase
  keys. There is no swipe and no double tap. A symbol passed through within 2.5 s is not counted (see below).
- A mistake is an entry that breaks a rule: three in a row, more than half of a row or column in one symbol, or
  two identical complete rows or columns. It is marked and counted, once per cell and symbol, only if the break
  is still there about 2.5 s later or on moving to another cell. An entry that merely differs from the solution is
  neither marked nor counted.
- Hints, undo, restart, replay, ranking and the fallback bank work as in Sudoku. No pencil notes.

### Crowns

- A square grid of coloured regions (a one-star Star Battle). Place one crown in every row, column and region;
  crowns never touch, not even diagonally. Easy is 6x6, medium 7x7, hard 8x8; one solution each.
- Easy needs only "only cell left" deductions; medium also needs confinement (a region or line that must hold its
  crown inside another); hard also needs pairs and triples of regions and lines. A puzzle is rated by the hardest
  technique a solver that never guesses needs.
- Release date: 1 December 2026, launch day (`crownsReleaseDate`), for easy testing. Crowns exists from that day only and is never made,
  unlocked, counted or pregenerated for an earlier day; on those days its home tile stays, disabled, saying
  "Arrives on ...", and the date strip and streak ignore it. The other puzzles are unchanged.
- Regions are told apart without colour: a thick border and a letter (A, B, ...) in each region's first cell.
  All colours meet WCAG AA in light and dark.
- Tapping a cell selects it and cycles it: empty, X, crown, empty. An X is a pencil note, "no crown here", and
  never counts. Each tap is one move and one undo step, and a crown passed through within 2.5 s is not counted.
  Hinted cells do not change, nor does anything while a hint is open. Tapping and swiping are the only input: no
  crown, erase or Notes keys. A cell the helper crossed out is still empty, so its first tap stores an X.
- Swiping from an empty cell (crossed out by the helper counts as empty) stores an X in every empty cell passed;
  from an X it removes Xs. Crowns and hinted cells are never touched, and a swipe starting on one does nothing.
  The whole swipe is one move and one undo step, and the page does not scroll with it.
- A mistake is a crown that shares a row, column or region with another crown, or touches one. It is marked and
  counted, once per cell, only if that is still so about 2.5 s later or on moving to another cell. A crown that
  merely differs from the solution is neither marked nor counted.
- Hints (the next crown logic finds, explained as above), undo, restart, replay, ranking and the fallback bank
  work as in Sudoku.
- Helper "Cross out cells a crown rules out" (`auto_cross`, on by default, in the puzzle settings): shows a quiet
  cross in empty cells that share a row, column or region with a crown you placed, or touch it. It follows only
  your own crowns, never the solution (a wrong crown crosses out its own cells and reveals nothing), is not
  stored as a note and never counts as a mistake.
- A solved Crowns opens read-only like the other puzzles, with its crowns and region letters.

### Bridges

- Numbered islands on a grid (Hashiwokakero). Join them with straight bridges, across or down, one or two between
  the same pair, never crossing, so that every island has as many bridges as its number and all islands are
  connected. Easy is 7x7, medium 9x9, hard 10x10; one solution each.
- Easy needs only the island count (an island's number against the lines still open to it); medium also needs
  neighbour limits (a line takes no more than the island at its other end needs; two 1s are never joined, nor two 2s
  twice); hard also needs the only open line between two parts of the board, and closed groups. A puzzle is rated by
  the hardest technique a solver that never guesses needs.
- Release date: 1 December 2026, launch day (`bridgesReleaseDate`), for easy testing. Bridges exists from that day only and is never made,
  unlocked, counted or pregenerated for an earlier day; on those days its home tile stays, disabled, saying
  "Arrives on ...", and the date strip and streak ignore it. The other puzzles are unchanged.
- Touch: tap between two islands to cycle one, two, none (the hit area is generous and reaches beside the line), or
  drag from an island towards its neighbour. The board scales to the screen and fits 360 dp phones and tablets.
- Mistakes: only what visibly breaks a rule: an island with more bridges than its number, or a connected group of
  full islands cut off from the others. The line just changed is marked and counted, once per line and count, only if
  it still does so about 2.5 s later or on moving to another line. A line that merely differs from the solution is
  neither marked nor counted. Hints (the next bridge logic finds,
  explained as above; a bridge count is told as "must have at least", only where that is verified), undo, restart,
  replay, ranking and the fallback bank work as in Sudoku. A hint locks its bridges: undo and restart keep them.
- Helper "Dim finished islands" (`complete_islands`, in the puzzle settings): fades an island that has as many
  bridges as its number. It follows only your own bridges, never the solution.
- A solved Bridges opens read-only like the other puzzles, with its bridges.

### Mines

- Release date: 1 December 2026, launch day (`minesReleaseDate`), for easy testing. Mines exists from that day only and is never made,
  unlocked, counted or pregenerated for an earlier day; on those days its home tile stays, disabled, saying
  "Arrives on ...", and the date strip and streak ignore it. The other puzzles are unchanged.
- A grid of covered cells, some hiding a mine. Easy is 8x8 with 10 mines, medium 8x10 with 15, hard 9x11 with 20.
  Goal: open every cell that has no mine. A number counts the mines in the cells around it. Some cells are open from
  the start, and from there the puzzle never needs a guess.
- Tap a cell to open it; press and hold (about 300 ms, with haptic feedback) flags or unflags a cell you think is a
  mine. A flag protects its cell: tapping it does nothing.
  Opening a mine is one mistake and the game goes on.
- Hint explains the next cell logic can decide, or a wrong flag, with the cells it rests on. Fill it in opens a safe
  cell or flags a mine, and locks it. Undo takes back only your own flags; restart keeps hinted cells. The scoreboard
  adds 60 s per hint and 20 s per mistake.

### Rivals

- Until 31 December 2026 each puzzle has its own few rivals. From 1 January 2027 (`castFrom`) it is one cast of 12
  recurring rivals in every puzzle. Earlier days, and results already stored, keep their rivals.
- Their names are drawn once per device from a pool, so they differ between devices; their moves and times do not.
- Each has a skill profile: speed, how often it slips or takes a hint, and a stronger and a weaker puzzle.
- They are simulated and always labelled as rivals, never as real people.
- A result shows 1-3 stars (3 for beating at least three quarters of the rivals, 2 for at least half) and how many
  you beat.

### Solved puzzles

- Opening a puzzle that already has a result shows it read-only: the finished board, the stored result and the
  scoreboard as it was, marked "Solved · read only". No input, timer, hints or settings, and nothing is written
  (no result, saved game, helper setting or puzzle cache). Playing it again is only offered right after solving it.
- Share sends the first result as spoiler-free text through the Android share sheet; elsewhere it is copied.

### Infinite

- An endless puzzle of any type, from the Infinite entry on the home screen (shown once the app has launched), or
  "Surprise me" for a random type. Its difficulty is random.
- Each puzzle is made from published generators with a random seed, not a day's puzzle.
- One unfinished puzzle is kept per type, and continued on return; the next one is made ahead, in memory.
- Only a solved count is kept. Infinite puzzles never count for the streak, the daily results, the scoreboard or
  any unlock, and have no rivals.

### Pregeneration

- Sudoku, Takuzu, Crowns, Bridges and Mines are made in a background isolate, never on the UI thread, while the app is open: today's
  missing puzzles first (the one opened last first), then tomorrow's (nothing for a puzzle on a day before its release), then the selected past day. Opening a
  puzzle that is not ready makes it at once and the queue waits.
- Made puzzles are cached on the device (`puzzle1|...` keys, last 7 days to tomorrow); an entry is checked
  on reading and dropped if it is not exactly what generating gives.

## Commands

Only Docker is needed; the toolchain is in the `Dockerfile`. The first run downloads several GB.

    tool/dev.sh analyze   # format check and static analysis
    tool/dev.sh test      # unit and widget tests
    tool/dev.sh apk       # debug APK
    tool/dev.sh shell     # shell with flutter on the PATH

To regenerate the screenshots in `docs/screenshots/` (by hand; not part of the tests), run
`flutter test tool/screenshots_test.dart` in `tool/dev.sh shell`.

## Website

`site/` is the website (Angular, with the puzzle engine compiled from `lib/core`), made for
https://basmulder03.github.io/dailygrid/. The app links to it from Settings. It is built in Docker too:

    tool/site.sh check    # engine, lint, tests, messages and build

Deployment is off until you turn it on:

1. `git mv site/deploy/pages.yml .github/workflows/pages.yml`, then commit and merge it into `main`.
2. In the repository, set Settings > Pages > Source to "GitHub Actions".

## Add a language

1. Copy `lib/l10n/app_en.arb` to `lib/l10n/app_<lang>.arb`, set `@@locale` and translate the messages (the `@`
   entries stay in the English file). Keep placeholders and the keys of `plural` and `select` as they are.
2. Add `Locale('<lang>')` to `shippedLocales` in `lib/ui/app.dart`, and the language to a `CFBundleLocalizations` array
   in `ios/Runner/Info.plist`.

Dates and numbers follow the locale by themselves. Rival names (those of the frozen generators and the cast's
pool) stay untranslated.

`lib/l10n/app_en_XA.arb` is a pseudo-locale made from the English file, which `test/pseudo_locale_test.dart`
uses to find hardcoded text and layouts too tight for longer text. It is not shipped. After changing
`app_en.arb`, run `dart run tool/pseudo_arb.dart` in `tool/dev.sh shell` and commit the result.

## Install the APK

`tool/dev.sh apk` writes `build/app/outputs/flutter-apk/app-debug.apk`.

- Over USB, with USB debugging on: `adb install -r build/app/outputs/flutter-apk/app-debug.apk`
- Without adb: copy the file to the phone, open it, and allow installing from that source.

The debug signing key lives in the `dailygrid-android` Docker volume, so later builds on the same
machine update the installed app. An APK signed with another key needs the old app uninstalled first,
which deletes its progress. Removing that volume creates a new key.

iOS has a project (`ios/`) with the same bundle id; building it needs macOS and Xcode.
