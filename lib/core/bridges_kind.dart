/// Bridges as a [PuzzleKind]: its rules of play, not its generator.
library;

import 'dart:collection';

import 'bridges.dart';
import 'bridges_explain.dart';
import 'hint.dart';
import 'puzzle.dart';
import 'registry.dart';

const bridgesKind = BridgesKind();

class BridgesKind extends PuzzleKind<BridgesPuzzle, BridgeMove> {
  const BridgesKind();

  @override
  String get id => 'bridges';

  @override
  List<GeneratorEntry<BridgesPuzzle, BridgeMove>> get registry =>
      bridgesRegistry;

  @override
  int get rivalCount => BridgesV1.rivalCount;

  @override
  bool get generatesInBackground => true;

  @override
  Ranking get ranking => Ranking.timeWithPenalties;

  @override
  bool get explainsHints => true;

  @override
  Object? encodePuzzle(BridgesPuzzle puzzle) => {
    'picture': puzzle.picture,
    'bank': puzzle.fromBank,
  };

  @override
  BridgesPuzzle decodePuzzle(Object? json, Difficulty difficulty) {
    final map = json as Map<String, dynamic>;
    final picture = map['picture'] as String;
    final fromBank = map['bank'] as bool;
    final size = bridgesSize(difficulty);
    if (picture.length != size * size ||
        !RegExp(r'^[.1-8]+$').hasMatch(picture) ||
        !RegExp('[1-8]').hasMatch(picture)) {
      throw const FormatException('not a Bridges board');
    }
    final board = bridgesMapOf(picture);
    final analysis = analyseBridges(board);
    if (!analysis.solved || analysis.level != difficulty.index + 1) {
      throw const FormatException('not a Bridges of this difficulty');
    }
    return BridgesPuzzle(
      map: board,
      solution: analysis.board,
      difficulty: difficulty,
      steps: analysis.steps,
      fromBank: fromBank,
    );
  }

  @override
  BridgesRules rules(BridgesPuzzle puzzle) => BridgesRules(puzzle);

  @override
  SavedBoard decodeBoard(Object? board, Object? history) =>
      BridgesRules.decode(board, history);
}

/// The rules of play of one Bridges board. A line is a mistake only if it
/// visibly breaks a rule and is left to stand, see [settle]; it need not differ
/// from the solution. A hint locks a floor under its line: those bridges stay,
/// through undo and [restart].
class BridgesRules
    implements
        PuzzleRules<BridgeMove>,
        ExplainsHints,
        DefersMistakes<BridgeMove> {
  BridgesRules(this.puzzle)
    : _bridges = List.filled(puzzle.map.edges.length, 0),
      _floors = List.filled(puzzle.map.edges.length, 0);

  final BridgesPuzzle puzzle;
  List<int> _bridges;
  List<int> _floors;

  /// The line whose count [settle] has yet to judge.
  int? _pending;

  /// The line just changed, whose marks wait for [settle].
  int? _fresh;

  /// `edge * 4 + count` for every wrong count counted so far.
  final Set<int> _wrong = {};

  /// `[edge, count]` as it was before each change. The count carries
  /// [_unjudged] if it had not been judged yet.
  final List<List<int>> _history = [];

  BridgesMap get map => puzzle.map;
  List<int> get bridges => UnmodifiableListView(_bridges);
  List<int> get floors => UnmodifiableListView(_floors);

  /// The bridges that may be marked: without the line just changed.
  List<int> get markable {
    final fresh = _fresh;
    return fresh == null ? bridges : (List.of(_bridges)..[fresh] = 0);
  }

  /// Whether the bridges on [edge] were counted and still break a rule.
  bool isFlagged(int edge) =>
      edge != _fresh &&
      !_atFloor(edge) &&
      _wrong.contains(_code(edge)) &&
      _breaks(edge, markable);

  /// Whether [edge] is back at its hint floor. A line there is never a mistake
  /// of the player's: the hint put it there.
  bool _atFloor(int edge) =>
      _floors[edge] > 0 && _bridges[edge] == _floors[edge];

  /// The bit above the count in a history entry.
  static const _unjudged = 4;

  int _code(int edge) => edge * 4 + _bridges[edge];

  /// Whether an island of [edge] has too many bridges, or its bridges close a
  /// group of full islands off from the rest.
  bool _breaks(int edge, List<int> bridges) {
    if (bridges[edge] == 0) return false;
    final (a, b) = map.edges[edge];
    if (map.need(bridges, a) < 0 || map.need(bridges, b) < 0) return true;
    final group = map.reach(a, (e) => bridges[e] > 0);
    return group.length < map.islands &&
        group.every((i) => map.need(bridges, i) == 0);
  }

  @override
  bool get deferred => true;

  @override
  int targetOf(BridgeMove move) => move.edge;

  @override
  bool settle({int? keep}) {
    if (_fresh != keep) _fresh = null;
    final e = _pending;
    if (e == null || e == keep) return false;
    _pending = null;
    return !_atFloor(e) && _breaks(e, _bridges) && _wrong.add(_code(e));
  }

  @override
  bool get solved {
    for (var e = 0; e < _bridges.length; e++) {
      if (_bridges[e] != puzzle.solution[e]) return false;
    }
    return true;
  }

  @override
  bool get canUndo => _history.isNotEmpty;

  @override
  MoveResult apply(BridgeMove move) {
    final e = move.edge;
    final count = move.count;
    if (e < 0 ||
        e >= _bridges.length ||
        count < _floors[e] ||
        count > 2 ||
        count == _bridges[e] ||
        (count > 0 && map.blocked(_bridges, e))) {
      return MoveResult.ignored;
    }
    _history.add([e, _bridges[e] | (_pending == e ? _unjudged : 0)]);
    _bridges[e] = count;
    _pending = _fresh = e;
    return MoveResult.applied;
  }

  @override
  HintExplanation? explainHint() =>
      explainBridges(map, _bridges, puzzle.solution);

  @override
  MoveResult fillHint(HintExplanation hint) {
    final e = hint.args['edge'];
    final atLeast = hint.args['atLeast'];
    if (hint.kind != HintKind.place ||
        e is! int ||
        atLeast is! int ||
        e < 0 ||
        e >= _bridges.length ||
        atLeast <= _bridges[e] ||
        atLeast > puzzle.solution[e] ||
        map.blocked(_bridges, e)) {
      return MoveResult.ignored;
    }
    _bridges[e] = atLeast;
    _floors[e] = atLeast;
    if (_pending == e) _pending = null;
    if (_fresh == e) _fresh = null;
    // Undo must not reach under the floor, nor build across it.
    _history.removeWhere(
      (entry) => entry[0] == e || map.crossing[e].contains(entry[0]),
    );
    return MoveResult.applied;
  }

  @override
  bool undo() {
    if (!canUndo) return false;
    final [e, count] = _history.removeLast();
    _bridges[e] = count & ~_unjudged;
    // A count never judged must not escape by having been replaced.
    _pending = count & _unjudged != 0 ? e : null;
    _fresh = e;
    return true;
  }

  @override
  void restart() {
    _bridges = List.of(_floors);
    _history.clear();
    _pending = _fresh = null;
  }

  @override
  SavedBoard encode() => SavedBoard(
    <String, Object>{
      'bridges': List<int>.of(_bridges),
      'floors': List<int>.of(_floors),
      'wrong': _wrong.toList()..sort(),
      'pending': ?_pending,
    },
    [for (final entry in _history) List<int>.of(entry)],
  );

  /// Reads the JSON values of a saved game. Throws a [FormatException] if
  /// anything is missing or out of range.
  static SavedBoard decode(Object? board, Object? history) {
    Never bad() => throw const FormatException('not a Bridges save');
    List<int> read(Object? list, int limit) {
      if (list is! List || list.any((v) => v is! int || v < 0 || v >= limit)) {
        bad();
      }
      return List<int>.from(list);
    }

    if (board is! Map || history is! List) bad();
    final bridges = read(board['bridges'], 3);
    final edges = bridges.length;
    final floors = read(board['floors'], 3);
    if (floors.length != edges) bad();
    final entries = <Object>[];
    for (final raw in history) {
      final entry = read(raw, edges < 7 ? 7 : edges);
      if (entry.length != 2 ||
          entry[0] >= edges ||
          entry[1] > _unjudged + 2 ||
          entry[1] & ~_unjudged > 2) {
        bad();
      }
      entries.add(entry);
    }
    return SavedBoard(<String, Object>{
      'bridges': bridges,
      'floors': floors,
      'wrong': read(board['wrong'], edges * 4),
      if (board['pending'] != null)
        'pending': read([board['pending']], edges).single,
    }, entries);
  }

  /// Throws a [FormatException], changing nothing, if [saved] does not belong
  /// to this puzzle.
  @override
  void restore(SavedBoard saved) {
    final json = saved.board as Map<String, Object?>;
    final bridges = List<int>.of(json['bridges'] as List<int>);
    final floors = List<int>.of(json['floors'] as List<int>);
    final wrong = (json['wrong'] as List<int>).toSet();
    final history = [
      for (final entry in saved.history) List<int>.of(entry as List<int>),
    ];
    final solution = puzzle.solution;
    bool crossed(List<int> board) => Iterable<int>.generate(
      board.length,
    ).any((e) => board[e] > 0 && map.blocked(board, e));
    bool fits() {
      if (bridges.length != solution.length) return false;
      for (var e = 0; e < bridges.length; e++) {
        if (floors[e] > solution[e] || bridges[e] < floors[e]) return false;
      }
      if (!wrong.every((code) => code % 4 >= 1 && code % 4 <= 2)) {
        return false;
      }
      if (crossed(bridges)) return false;
      // Every board undo can go back to is one play could have made.
      final earlier = List.of(bridges);
      for (final [e, entry] in history.reversed) {
        final count = entry & ~_unjudged;
        if (count < floors[e]) return false;
        earlier[e] = count;
        if (crossed(earlier)) return false;
      }
      // A finished board is never saved.
      return Iterable<int>.generate(
        bridges.length,
      ).any((e) => bridges[e] != solution[e]);
    }

    if (!fits()) throw const FormatException('not a save of this puzzle');
    _bridges = bridges;
    _floors = floors;
    _wrong
      ..clear()
      ..addAll(wrong);
    _history
      ..clear()
      ..addAll(history);
    _pending = _fresh = json['pending'] as int?;
  }
}
