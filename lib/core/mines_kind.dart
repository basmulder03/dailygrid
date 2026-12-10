/// Mines as a [PuzzleKind]: its rules of play, not its generator. Not released
/// yet.
library;

import 'dart:collection';

import 'grid.dart';
import 'mines.dart';
import 'mines_solver.dart';
import 'puzzle.dart';
import 'registry.dart';

const minesKind = MinesKind();

class MinesKind extends PuzzleKind<MinesPuzzle, GridMove> {
  const MinesKind();

  @override
  String get id => 'mines';

  @override
  String get title => 'Mines';

  @override
  String get goal => 'Open every cell that has no mine.';

  @override
  List<GeneratorEntry<MinesPuzzle, GridMove>> get registry => minesRegistry;

  @override
  int get rivalCount => MinesV1.rivalCount;

  @override
  bool get generatesInBackground => true;

  @override
  Ranking get ranking => Ranking.timeWithPenalties;

  /// False for now: explained hints come in the last slice, before release.
  @override
  bool get explainsHints => false;

  @override
  MinesRules rules(MinesPuzzle puzzle) => MinesRules(puzzle);

  @override
  SavedBoard decodeBoard(Object? board, Object? history) {
    final map = board as Map<String, dynamic>;
    List<int> read(Object? list) => List<int>.from(list as List<dynamic>);
    return SavedBoard(<String, Object>{
      'opened': read(map['opened']),
      'flags': read(map['flags']),
      'wrong': read(map['wrong']),
    }, List<Object>.from(read(history)));
  }
}

/// A move opens a cell (`enter` with 1) or flags and unflags it (`note` with
/// 1). Opening a mine is a mistake the first time; the game goes on. Only flags
/// can be undone, because what was opened has been seen.
class MinesRules implements PuzzleRules<GridMove> {
  MinesRules(this.puzzle) : _view = puzzle.opening();

  final MinesPuzzle puzzle;

  /// The cells the player opened, mines included.
  final Set<int> _opened = {};
  final Set<int> _flags = {};

  /// The mines counted as mistakes, which survive [restart].
  final Set<int> _wrong = {};

  /// The cell of every flag change.
  final List<int> _history = [];
  List<int> _view;

  /// Per cell its number, [minesHidden], or [minesMine] for an opened mine.
  List<int> get view => UnmodifiableListView(_view);

  bool isFlagged(int cell) => _flags.contains(cell);

  int get minesLeft =>
      puzzle.mineCount -
      _flags.length -
      _view.where((v) => v == minesMine).length;

  @override
  bool get solved => _solves(_view);

  bool _solves(List<int> view) => Iterable<int>.generate(
    view.length,
  ).every((i) => puzzle.mines[i] == 1 || view[i] >= 0);

  @override
  bool get canUndo => _history.isNotEmpty;

  @override
  MoveResult apply(GridMove move) {
    final cell = move.cell;
    if (move.value != 1 ||
        cell < 0 ||
        cell >= _view.length ||
        _view[cell] != minesHidden) {
      return MoveResult.ignored;
    }
    if (move.action == GridAction.note) {
      _toggle(cell);
      _history.add(cell);
      return MoveResult.applied;
    }
    // A flag protects its cell.
    if (move.action != GridAction.enter || isFlagged(cell)) {
      return MoveResult.ignored;
    }
    _opened.add(cell);
    _view = _viewOf(_opened);
    // Opening a zero can open flagged cells: their flags go.
    _flags.removeWhere((c) => _view[c] != minesHidden);
    _history.removeWhere((c) => _view[c] != minesHidden);
    return puzzle.mines[cell] == 1 && _wrong.add(cell)
        ? MoveResult.mistake
        : MoveResult.applied;
  }

  void _toggle(int cell) {
    if (!_flags.remove(cell)) _flags.add(cell);
  }

  List<int> _viewOf(Set<int> opened) {
    final view = puzzle.opening();
    for (final cell in opened) {
      if (puzzle.mines[cell] == 1) {
        view[cell] = minesMine;
      } else {
        openMines(view, puzzle.mines, puzzle.width, cell);
      }
    }
    return view;
  }

  @override
  bool undo() {
    if (!canUndo) return false;
    _toggle(_history.removeLast());
    return true;
  }

  @override
  void restart() {
    _opened.clear();
    _flags.clear();
    _history.clear();
    _view = puzzle.opening();
  }

  @override
  SavedBoard encode() => SavedBoard(<String, Object>{
    'opened': _opened.toList(),
    'flags': _flags.toList(),
    'wrong': _wrong.toList(),
  }, List<Object>.of(_history));

  /// Throws a [FormatException], changing nothing, if [saved] does not belong
  /// to this puzzle.
  @override
  void restore(SavedBoard saved) {
    final map = saved.board as Map<String, Object?>;
    final opened = (map['opened'] as List<int>).toSet();
    final flags = (map['flags'] as List<int>).toSet();
    final wrong = (map['wrong'] as List<int>).toSet();
    final history = List<int>.from(saved.history);
    bool inRange(int c) => c >= 0 && c < _view.length;
    if (![...opened, ...flags, ...wrong, ...history].every(inRange)) {
      throw const FormatException('not a save of this puzzle');
    }
    final view = _viewOf(opened);
    if (![...flags, ...history].every((c) => view[c] == minesHidden) ||
        !wrong.every((c) => puzzle.mines[c] == 1) ||
        !opened.every((c) => puzzle.mines[c] == 0 || wrong.contains(c)) ||
        // A finished board is never saved.
        _solves(view)) {
      throw const FormatException('not a save of this puzzle');
    }
    _view = view;
    _opened
      ..clear()
      ..addAll(opened);
    _flags
      ..clear()
      ..addAll(flags);
    _wrong
      ..clear()
      ..addAll(wrong);
    _history
      ..clear()
      ..addAll(history);
  }
}
