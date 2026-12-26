/// The rules of play for grid puzzles with one solution.
library;

import 'dart:collection';

import 'grid.dart';
import 'hint.dart';
import 'puzzle.dart';

/// Entries, pencil notes and hints on a board with givens. A wrong entry is a
/// mistake the first time it is made. Hinted cells are locked, and they and the
/// mistakes already counted survive [restart]; a replay starts new rules.
///
/// With [deferred], an entry is a mistake only if it visibly breaks a rule and
/// is left to stand, see [settle]; it need not differ from the solution.
class GridRules
    implements PuzzleRules<GridMove>, ExplainsHints, DefersMistakes<GridMove> {
  GridRules({
    required this.givens,
    required this.solution,
    required this.symbols,
    required this.nextHint,
    this.explain,
    required this.clashes,
    this.notesAllowed = false,
    this.deferred = false,
    this.puzzle,
  }) : _cells = List.of(givens),
       _notes = List.filled(givens.length, 0);

  final List<int> givens;
  final List<int> solution;

  /// Entries are 1 to this.
  final int symbols;
  final bool notesAllowed;
  @override
  final bool deferred;

  /// The kind's id, where the words for a wrong entry need it: its value is
  /// not what the player sees.
  final String? puzzle;

  /// The logic solver's next cell on a board without wrong entries.
  final GridHint? Function(List<int> board) nextHint;

  /// Why [nextHint] gives the cell it gives, on the same board. Without it a
  /// hint is explained by the technique's name alone.
  final HintExplanation? Function(List<int> board)? explain;

  /// The cells that break a rule together with the entry in a cell, for the
  /// explanation of a wrong entry. Empty if it breaks none by itself.
  final List<int> Function(List<int> board, int cell) clashes;

  List<int> _cells;
  List<int> _notes;
  final Set<int> _hinted = {};

  /// The cell whose entry [settle] has yet to judge, when [deferred].
  int? _pending;

  /// The cell just changed, whose marks wait for [settle].
  int? _fresh;

  /// `cell * 16 + value` for every wrong entry counted so far.
  final Set<int> _wrong = {};

  /// `[cell, value, notes]` as they were before each change, then `peer,
  /// notes` for each peer whose notes [clearNote] took a note off with it.
  /// The notes carry [_unjudged] if the value had not been judged yet.
  final List<List<int>> _history = [];

  /// `peer, notes` pairs from [clearNote], for the next change.
  final List<int> _cleared = [];
  GridHint? _lastHint;

  /// The history entry that a joining cross adds to.
  List<int>? _swipe;

  List<int> get cells => UnmodifiableListView(_cells);

  /// Per cell, bit `value - 1` for every pencil note.
  List<int> get notes => UnmodifiableListView(_notes);

  /// The hint just given, until the next change.
  GridHint? get lastHint => _lastHint;

  bool isGiven(int cell) => givens[cell] != 0;
  bool isHinted(int cell) => _hinted.contains(cell);
  bool isLocked(int cell) => isGiven(cell) || isHinted(cell);
  bool isWrong(int cell) => _cells[cell] != 0 && _cells[cell] != solution[cell];

  /// The board that may be marked: without the entry just changed.
  List<int> get markable {
    final fresh = _fresh;
    return fresh == null ? cells : (List.of(_cells)..[fresh] = 0);
  }

  /// Whether the entry in [cell] was counted and still breaks a rule.
  bool isFlagged(int cell) =>
      cell != _fresh &&
      !isLocked(cell) &&
      _wrong.contains(_code(cell)) &&
      clashes(markable, cell).isNotEmpty;

  /// The bit above the notes in a history entry.
  int get _unjudged => 1 << symbols;

  int _code(int cell) => cell * 16 + _cells[cell];
  bool _breaks(int cell) =>
      _cells[cell] != 0 && clashes(_cells, cell).isNotEmpty;

  @override
  int targetOf(GridMove move) => move.cell;

  @override
  bool settle({int? keep}) {
    if (_fresh != keep) _fresh = null;
    final cell = _pending;
    if (cell == null || cell == keep) return false;
    _pending = null;
    return _breaks(cell) && _wrong.add(_code(cell));
  }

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
    final result = _apply(move);
    _cleared.clear();
    return result;
  }

  MoveResult _apply(GridMove move) {
    if (move.action == GridAction.hint) return _hint();
    if (move.action == GridAction.fill) {
      return _fill(move.cell, move.value, 'hint') == null
          ? MoveResult.ignored
          : MoveResult.applied;
    }
    final cell = move.cell;
    final value = move.value;
    if (cell < 0 || cell >= _cells.length || value < 0 || value > symbols) {
      return MoveResult.ignored;
    }
    if (isLocked(cell)) return MoveResult.ignored;
    if (move.action == GridAction.cross) return _cross(move);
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
    if (deferred) {
      _pending = _fresh = cell;
    } else if (isWrong(cell) && _wrong.add(_code(cell))) {
      return MoveResult.mistake;
    }
    return MoveResult.applied;
  }

  /// Crosses are notes, so they leave a pending entry as it is.
  MoveResult _cross(GridMove move) {
    final cell = move.cell;
    if (!notesAllowed ||
        move.value > 1 ||
        _cells[cell] != 0 ||
        _notes[cell] & 1 == move.value) {
      return MoveResult.ignored;
    }
    // Not if anything else has happened since, such as an undo.
    final join = move.join && identical(_history.lastOrNull, _swipe);
    if (join) {
      _swipe!.addAll([cell, _notes[cell]]);
    } else {
      _history.add(_swipe = [cell, 0, _notes[cell]]);
    }
    _notes[cell] ^= 1;
    _lastHint = null;
    return join ? MoveResult.continued : MoveResult.applied;
  }

  /// Takes the pencil note [value] off [cell], if it is there. A tidy-up of the
  /// notes, not a move: it never counts. Call it just before the move it goes
  /// with, and that move's undo brings the note back.
  bool clearNote(int cell, int value) {
    final bit = 1 << (value - 1);
    if (_cells[cell] != 0 || _notes[cell] & bit == 0) return false;
    var recorded = false;
    for (var i = 0; i < _cleared.length; i += 2) {
      if (_cleared[i] == cell) recorded = true;
    }
    if (!recorded) _cleared.addAll([cell, _notes[cell]]);
    _notes[cell] &= ~bit;
    return true;
  }

  void _remember(int cell) {
    final notes = _notes[cell] | (_pending == cell ? _unjudged : 0);
    _history.add([cell, _cells[cell], notes, ..._cleared]);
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
      hint = GridHint(cell, solution[cell], 'solution');
    }
    _lock(hint);
    return MoveResult.hint;
  }

  void _lock(GridHint hint) {
    _cells[hint.cell] = hint.value;
    _notes[hint.cell] = 0;
    _hinted.add(hint.cell);
    if (_pending == hint.cell) _pending = null;
    if (_fresh == hint.cell) _fresh = null;
    // Undo must not reach a locked cell.
    for (var i = _history.length - 1; i >= 0; i--) {
      final entry = _history[i];
      if (entry[0] != hint.cell) continue;
      // With one symbol (Crowns), more cells in an entry are a swipe: keep
      // the step for the others.
      var next = 3;
      while (next < entry.length && isLocked(entry[next])) {
        next += 2;
      }
      if (symbols == 1 && next < entry.length) {
        _history[i] = [entry[next], 0, ...entry.sublist(next + 1)];
      } else {
        _history.removeAt(i);
      }
    }
    _lastHint = hint;
  }

  /// Locks [cell] with its solution [value] if that is an empty, unlocked
  /// cell; null if it is not.
  GridHint? _fill(int cell, int value, String technique) {
    if (cell < 0 ||
        cell >= _cells.length ||
        _cells[cell] != 0 ||
        isLocked(cell) ||
        value != solution[cell]) {
      return null;
    }
    final hint = GridHint(cell, value, technique);
    _lock(hint);
    return hint;
  }

  @override
  HintExplanation? explainHint() {
    for (var cell = 0; cell < _cells.length; cell++) {
      if (!isWrong(cell)) continue;
      final clash = clashes(_cells, cell);
      return HintExplanation(
        technique: 'conflict',
        kind: HintKind.conflict,
        cell: cell,
        value: _cells[cell],
        evidence: clash,
        args: {'size': _size, 'clash': clash.isNotEmpty, 'puzzle': ?puzzle},
      );
    }
    final board = List.of(_cells);
    final explained = explain?.call(board);
    if (explained != null) return explained;
    final hint = nextHint(board);
    if (hint != null) {
      return HintExplanation(
        technique: 'logic',
        kind: HintKind.place,
        cell: hint.cell,
        value: hint.value,
        args: {'size': _size, 'label': hint.technique},
      );
    }
    // Logic is stuck, which its own puzzles never leave it: just show one.
    final cell = board.indexOf(0);
    if (cell < 0) return null;
    return HintExplanation(
      technique: 'solution',
      kind: HintKind.place,
      cell: cell,
      value: solution[cell],
      args: {'size': _size},
    );
  }

  int get _size {
    var side = 1;
    while (side * side < _cells.length) {
      side++;
    }
    return side;
  }

  @override
  MoveResult fillHint(HintExplanation hint) {
    if (hint.kind != HintKind.place) return MoveResult.ignored;
    return _fill(hint.cell, hint.value, hint.technique) == null
        ? MoveResult.ignored
        : MoveResult.applied;
  }

  @override
  bool undo() {
    if (!canUndo) return false;
    final [cell, value, notes, ...cleared] = _history.removeLast();
    _cells[cell] = value;
    _notes[cell] = notes & ~_unjudged;
    for (var i = 0; i < cleared.length; i += 2) {
      final peer = cleared[i];
      if (_cells[peer] == 0 && !isLocked(peer)) _notes[peer] = cleared[i + 1];
    }
    // An entry never judged must not escape by having been erased.
    _pending = deferred && notes & _unjudged != 0 ? cell : null;
    _fresh = deferred ? cell : null;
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
    _pending = _fresh = null;
    _lastHint = null;
  }

  @override
  SavedBoard encode() => SavedBoard(
    <String, Object>{
      'cells': List<int>.of(_cells),
      'notes': List<int>.of(_notes),
      'hinted': _hinted.toList()..sort(),
      'wrong': _wrong.toList()..sort(),
      'pending': ?_pending,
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
      if (entry.length < 3 ||
          entry.length.isEven ||
          entry[0] < 0 ||
          entry[0] >= size ||
          entry[1] < 0 ||
          entry[1] > symbols ||
          entry[2] < 0 ||
          entry[2] >= 2 << symbols) {
        throw const FormatException('bad history');
      }
      for (var i = 3; i < entry.length; i += 2) {
        if (entry[i] < 0 ||
            entry[i] >= size ||
            entry[i + 1] < 0 ||
            entry[i + 1] >= 1 << symbols) {
          throw const FormatException('bad history');
        }
      }
      entries.add(entry);
    }
    return SavedBoard(<String, Object>{
      'cells': cells,
      'notes': notes,
      'hinted': read(json['hinted'], size),
      'wrong': read(json['wrong'], size * 16),
      if (json['pending'] != null)
        'pending': read([json['pending']], size).single,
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
                (deferred || value != solution[cell]);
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
    _pending = _fresh = deferred ? json['pending'] as int? : null;
    _cleared.clear();
    _lastHint = null;
  }
}
