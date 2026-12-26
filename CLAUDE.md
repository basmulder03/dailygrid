# Dailygrid

Product decisions are in README.md and are binding.

## Commands

Run everything in Docker; there is no local Flutter.

- `tool/dev.sh analyze` (includes the `dart format` check)
- `tool/dev.sh test`
- `tool/dev.sh apk`
- `tool/site.sh check` (the website in `site/`)
- `tool/dev.sh shell` (for example `dart format lib test`)

The Flutter version is pinned in `Dockerfile` and `.github/workflows/ci.yml`; change both together.

## Never change a published generator version

Every day from `launchDate` on is published. Its board and rival scoreboard must stay the same.

- `lib/core/prng.dart`, `LightsOutV1` in `lib/core/lights_out.dart` (difficulty bands, generator,
  solver tie-breaks, rival names and costs) and the seed format are frozen.
- So are all of `lib/core/sudoku.dart` (`SudokuV1`) and `lib/core/takuzu.dart` (`TakuzuV1`): generator, logic
  solver and its order, fallback bank and rivals. `test/sudoku_pinned_test.dart` and
  `test/takuzu_pinned_test.dart` guard them. The solvers also give the hints.
- To change behaviour, add a new engine (`LightsOutV2`) and append it to `lightsOutRegistry` in
  `lib/core/registry.dart` with a future `effectiveFrom`. Never edit or remove an entry. The same goes for
  the other puzzles and their registries.
- The rival cast V1 in `lib/core/cast.dart` (profiles, formulas, `castFrom`, simulation) is published and frozen
  too: change it only by adding a new cast version from a later date. The name pool in `lib/data/cast_names.dart`
  may be edited, since stored names never change.
- `test/pinned_test.dart` guards this. The rival cast is guarded by the "pinned results" test in `test/cast_test.dart`.
  If either fails, fix the code, not the pinned values.

## Every puzzle explains its hints

`PuzzleKind.explainsHints` has no default. A kind that returns true has rules that implement `ExplainsHints`
(`lib/core/hint.dart`): `explainHint()` gives a `HintExplanation` (technique id, cell, value, focus and evidence
cells, args; never English text) and changes nothing, and `fillHint` applies it. Put the explanation in a new file
(`lib/core/<puzzle>_explain.dart`) that calls the frozen solver for the cell and value and works out the cells
from the board; never edit a frozen solver for it. The words are in `lib/ui/hint_text.dart` and `lib/l10n/app_en.arb`. This applies to every
future puzzle (Bridges, Mines): a new kind is not done without it. Lights Out's hint is a light of a shortest solution.

## Layout

- `lib/core`: pure Dart, no Flutter imports.
- `lib/data`: progress and state (`ChangeNotifier`).
- `lib/ui`: widgets (`ListenableBuilder`).
- Only runtime dependencies: `shared_preferences`, plus `flutter_localizations` and `intl` (needed by #46).
