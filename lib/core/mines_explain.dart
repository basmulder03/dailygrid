/// Why Mines' next hint is right, worked out from the board.
///
/// The solver of mines_solver.dart picks the cell. A flag of the player's own is
/// never taken as proof: only open cells, opened mines and flags a hint placed
/// are known.
library;

import 'hint.dart';
import 'mines.dart';
import 'mines_solver.dart';

/// The explanation of the next hint, or null if every safe cell is open. The
/// value is 1 for a mine and 0 for a safe cell. A wrong flag comes first, as a
/// conflict. [locked] are the cells earlier hints filled.
///
/// The evidence is the numbers the reasoning uses and the known mines they
/// count. A mine the player has already flagged is no news, so the solver is
/// asked again with it proven, and its numbers join the evidence (`chain`).
HintExplanation? explainMines(
  MinesPuzzle puzzle,
  List<int> view,
  Set<int> flags,
  Set<int> locked,
) {
  final width = puzzle.width;
  List<int> around(int cell) => neighbours(cell, width, view.length);
  HintExplanation make(
    String technique,
    int cell,
    int value, {
    HintKind kind = HintKind.place,
    List<int> focus = const [],
    List<int> evidence = const [],
    Map<String, Object> args = const {},
  }) => HintExplanation(
    technique: 'mines.$technique',
    kind: kind,
    cell: cell,
    value: value,
    focus: focus,
    evidence: evidence,
    args: {'size': width, ...args},
  );

  bool marked(int c) => flags.contains(c) || view[c] == minesMine;
  for (var flag = 0; flag < view.length; flag++) {
    if (!flags.contains(flag) || puzzle.mines[flag] == 1) continue;
    // A number next to it with more flags and mines around than it counts.
    for (final n in around(flag)) {
      if (view[n] >= 0 && around(n).where(marked).length > view[n]) {
        return make(
          'flag',
          flag,
          1,
          kind: HintKind.conflict,
          evidence: [n, ...around(n).where((c) => c != flag && marked(c))],
          args: {'number': view[n]},
        );
      }
    }
    return make('flag', flag, 1, kind: HintKind.conflict);
  }

  final known = [
    for (var i = 0; i < view.length; i++)
      locked.contains(i) && flags.contains(i) ? minesMine : view[i],
  ];
  final shown = {
    for (var i = 0; i < known.length; i++)
      if (known[i] == minesMine) i,
  };
  // The player's flags proven so far, and how.
  final proofs = <int, MinesDeduction>{};
  while (true) {
    final step = nextMinesDeduction(known, width, puzzle.mineCount);
    if (step == null) break;
    if (step.mine && flags.contains(step.cell)) {
      proofs[step.cell] = step;
      known[step.cell] = minesMine;
      continue;
    }
    // This step, and the proofs it stands on.
    final needed = [step];
    final used = <int>{};
    for (var i = 0; i < needed.length; i++) {
      final s = needed[i];
      for (final MapEntry(key: cell, value: proof) in proofs.entries) {
        if ((s.technique == MinesTechnique.total ||
                s.clues.any((c) => around(c).contains(cell))) &&
            used.add(cell)) {
          needed.add(proof);
        }
      }
    }
    // Counting the mines left uses every known mine on the board.
    final counted = needed.any((s) => s.technique == MinesTechnique.total);
    final numbers = {for (final s in needed) ...s.clues};
    final near = {for (final n in numbers) ...around(n)};
    final evidence = {
      ...numbers,
      ...counted ? shown : shown.where(near.contains),
    };
    return make(
      counted
          ? 'total'
          : used.isEmpty
          ? step.technique.name
          : 'chain',
      step.cell,
      step.mine ? 1 : 0,
      focus: [
        for (var c = 0; c < view.length; c++)
          if (view[c] == minesHidden &&
              !evidence.contains(c) &&
              (counted || near.contains(c)))
            c,
      ],
      evidence: evidence.toList()..sort(),
      args: {
        'total': puzzle.mineCount,
        // For one number: where it is, and what is around it.
        'at': step.clues.firstOrNull ?? 0,
        'number': view[step.clues.firstOrNull ?? 0],
        'found': around(
          step.clues.firstOrNull ?? 0,
        ).where(shown.contains).length,
        'covered': around(
          step.clues.firstOrNull ?? 0,
        ).where((c) => known[c] == minesHidden).length,
      },
    );
  }
  // Logic is stuck: just show a safe cell, next to an open one if possible.
  final safe = [
    for (var i = 0; i < view.length; i++)
      if (view[i] == minesHidden && puzzle.mines[i] == 0) i,
  ];
  if (safe.isEmpty) return null;
  return make(
    'beyond',
    safe.firstWhere(
      (c) => around(c).any((n) => view[n] >= 0),
      orElse: () => safe.first,
    ),
    0,
  );
}
