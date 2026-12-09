/// The rules of play for grid puzzles with one solution.
library;

import 'dart:collection';

import 'grid.dart';
import 'puzzle.dart';

/// Entries, pencil notes and hints on a board with givens. A wrong entry is a
/// mistake the first time it is made. Hinted cells are locked, and they and the
/// mistakes already counted survive [restart]; a replay starts new rules.
class GridRules implements PuzzleRules<GridMove> {
  GridRules({
    required this.givens,
    required this.solution,
    required this.symbols,
    required this.nextHint,
    this.notesAllowed = false,
  }) : _cells = List.of(givens),
       _notes = List.filled(givens.length, 0);

  final List<int> givens;
  final List<int> solution;

  /// Entries are 1 to this.
  final int symbols;
  final bool notesAllowed;

  /// The logic solver's next cell on a board without wrong entries.
  final GridHint? Function(List<int> board) nextHint;

  List<int> _cells;
  List<int> _notes;
  final Set<int> _hinted = {};

  /// `cell * 16 + value` for every wrong entry counted so far.
  final Set<int> _wrong = {};

  /// `[cell, value, notes]` as they were before each change.
  final List<List<int>> _history = [];
  GridHint? _lastHint;

  List<int> get cells => UnmodifiableListView(_cells);

  /// Per cell, bit `value - 1` for every pencil note.
  List<int> get notes => UnmodifiableListView(_notes);

  /// The hint just given, until the next change.
  GridHint? get lastHint => _lastHint;

  bool isGiven(int cell) => givens[cell] != 0;
  bool isHinted(int cell) => _hinted.contains(cell);
  bool isLocked(int cell) => isGiven(cell) || isHinted(cell);
  bool isWrong(int cell) => _cells[cell] != 0 && _cells[cell] != solution[cell];

  @override
  bool get solved {
    for (var cell = 0; cell < _cells.length; cell++) {
      if (_cells[cell] != solution[cell]) return false;
    }
    return true;
  }

  @override
  bool get canUndo => _history.isNotEmpty;

  @override
  MoveResult apply(GridMove move) {
    if (move.action == GridAction.hint) return _hint();
    final cell = move.cell;
    final value = move.value;
    if (cell < 0 || cell >= _cells.length || value < 0 || value > symbols) {
      return MoveResult.ignored;
    }
    if (isLocked(cell)) return MoveResult.ignored;
    if (move.action == GridAction.note) {
      if (!notesAllowed || value == 0 || _cells[cell] != 0) {
        return MoveResult.ignored;
      }
      _remember(cell);
      _notes[cell] ^= 1 << (value - 1);
      return MoveResult.applied;
    }
    // Erasing also clears the notes of an empty cell.
    if (_cells[cell] == value && (value != 0 || _notes[cell] == 0)) {
      return MoveResult.ignored;
    }
    _remember(cell);
    _cells[cell] = value;
    _notes[cell] = 0;
    if (isWrong(cell) && _wrong.add(cell * 16 + value)) {
      return MoveResult.mistake;
    }
    return MoveResult.applied;
  }

  /// Takes the pencil note [value] off [cell], if it is there. A tidy-up of the
  /// notes, not a move: it is not undone, and never counts.
  bool clearNote(int cell, int value) {
    final bit = 1 << (value - 1);
    if (_cells[cell] != 0 || _notes[cell] & bit == 0) return false;
    _notes[cell] &= ~bit;
    return true;
  }

  void _remember(int cell) {
    _history.add([cell, _cells[cell], _notes[cell]]);
    _lastHint = null;
  }

  MoveResult _hint() {
    final board = [
      for (var cell = 0; cell < _cells.length; cell++)
        isWrong(cell) ? 0 : _cells[cell],
    ];
    var hint = nextHint(board);
    if (hint == null) {
      // Logic is stuck, which its own puzzles never leave it: just show one.
      final cell = board.indexOf(0);
      if (cell < 0) return MoveResult.ignored;
      hint = GridHint(cell, solution[cell], 'Solution');
    }
    _cells[hint.cell] = hint.value;
    _notes[hint.cell] = 0;
    _hinted.add(hint.cell);
    // Undo must not reach a locked cell.
    _history.removeWhere((entry) => entry[0] == hint!.cell);
    _lastHint = hint;
    return MoveResult.hint;
  }

  @override
  bool undo() {
    if (!canUndo) return false;
    final [cell, value, notes] = _history.removeLast();
    _cells[cell] = value;
    _notes[cell] = notes;
    _lastHint = null;
    return true;
  }

  @override
  void restart() {
    for (var cell = 0; cell < _cells.length; cell++) {
      if (!isHinted(cell)) _cells[cell] = givens[cell];
      _notes[cell] = 0;
    }
    _history.clear();
    _lastHint = null;
  }

  @override
  SavedBoard encode() => SavedBoard(
    <String, Object>{
      'cells': List<int>.of(_cells),
      'notes': List<int>.of(_notes),
      'hinted': _hinted.toList()..sort(),
      'wrong': _wrong.toList()..sort(),
    },
    [for (final entry in _history) List<int>.of(entry)],
  );

  /// Reads the JSON values of a saved game of a grid with one of [sizes] cells.
  /// Throws if anything is out of range.
  static SavedBoard decode(
    Object? board,
    Object? history, {
    required Set<int> sizes,
    required int symbols,
  }) {
    final json = board as Map<String, dynamic>;
    List<int> read(Object? list, int limit) {
      final values = List<int>.from(list as List<dynamic>);
      if (values.any((v) => v < 0 || v >= limit)) {
        throw const FormatException('value out of range');
      }
      return values;
    }

    final cells = read(json['cells'], symbols + 1);
    final size = cells.length;
    if (!sizes.contains(size)) throw const FormatException('wrong size');
    final notes = read(json['notes'], 1 << symbols);
    if (notes.length != size) throw const FormatException('wrong size');
    final entries = <Object>[];
    for (final raw in history as List<dynamic>) {
      final entry = List<int>.from(raw as List<dynamic>);
      if (entry.length != 3 ||
          entry[0] < 0 ||
          entry[0] >= size ||
          entry[1] < 0 ||
          entry[1] > symbols ||
          entry[2] < 0 ||
          entry[2] >= 1 << symbols) {
        throw const FormatException('bad history');
      }
      entries.add(entry);
    }
    return SavedBoard(<String, Object>{
      'cells': cells,
      'notes': notes,
      'hinted': read(json['hinted'], size),
      'wrong': read(json['wrong'], size * 16),
    }, entries);
  }

  /// Throws a [FormatException], changing nothing, if [saved] does not belong
  /// to this puzzle.
  @override
  void restore(SavedBoard saved) {
    final json = saved.board as Map<String, Object?>;
    final cells = List<int>.of(json['cells'] as List<int>);
    final notes = List<int>.of(json['notes'] as List<int>);
    final hinted = (json['hinted'] as List<int>).toSet();
    final wrong = (json['wrong'] as List<int>).toSet();
    final history = [
      for (final entry in saved.history) List<int>.of(entry as List<int>),
    ];
    bool fits() {
      if (cells.length != givens.length) return false;
      for (var cell = 0; cell < cells.length; cell++) {
        if (isGiven(cell) &&
            (cells[cell] != givens[cell] || notes[cell] != 0)) {
          return false;
        }
      }
      return hinted.every((c) => !isGiven(c) && cells[c] == solution[c]) &&
          wrong.every((code) {
            final cell = code ~/ 16;
            final value = code % 16;
            return !isGiven(cell) &&
                value >= 1 &&
                value <= symbols &&
                value != solution[cell];
          }) &&
          history.every((e) => !isGiven(e[0]) && !hinted.contains(e[0])) &&
          // A finished board is never saved.
          Iterable<int>.generate(
            cells.length,
          ).any((c) => cells[c] != solution[c]);
    }

    if (!fits()) throw const FormatException('not a save of this puzzle');
    _cells = cells;
    _notes = notes;
    _hinted
      ..clear()
      ..addAll(hinted);
    _wrong
      ..clear()
      ..addAll(wrong);
    _history
      ..clear()
      ..addAll(history);
    _lastHint = null;
  }
}
