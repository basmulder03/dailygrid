/// The words of an explained hint, in English.
///
/// Everything is chosen by [HintExplanation.technique] and its args, never by
/// the board, so a translation replaces this file's strings and nothing else.
library;

import '../core/hint.dart';

class HintWords {
  const HintWords(this.title, this.body);

  final String title;
  final String body;

  /// What a screen reader says.
  String get spoken => '$title. $body';
}

const _methods = {
  'hiddenSingle': 'Hidden single',
  'nakedSingle': 'Naked single',
  'pointing': 'Pointing',
  'claiming': 'Claiming',
  'nakedPair': 'Naked pair',
  'hiddenPair': 'Hidden pair',
  'nakedTriple': 'Naked triple',
  'hiddenTriple': 'Hidden triple',
  'xWing': 'X-Wing',
  'xyWing': 'XY-Wing',
  'single': 'Only cell left',
  'confinement': 'Confinement',
  'group': 'Pairs and triples',
};

const _takuzuTitles = {
  'pairs': 'Pairs',
  'sandwich': 'Sandwich',
  'balance': 'Count balance',
  'uniqueLines': 'Unique lines',
  'elimination': 'Balance elimination',
};

/// "row 3, column 4" for [cell] of a grid [size] across.
String hintPlace(int cell, int size) =>
    'row ${cell ~/ size + 1}, column ${cell % size + 1}';

/// The symbol [value] of the puzzle named by [technique].
String _symbol(String technique, int value) {
  if (technique.startsWith('takuzu.')) return '${value - 1}';
  if (technique.startsWith('crowns.')) return 'crown';
  return '$value';
}

String _unit(Map<String, Object> args) {
  final unit = args['unit']! as String;
  final index = args['index']! as int;
  return unit == 'region'
      ? 'region ${String.fromCharCode(65 + index)}'
      : '$unit ${index + 1}';
}

String _bridges(int n) => n == 1 ? '1 bridge' : '$n bridges';

/// Bridges hints are about a line between two islands, not a cell.
HintWords _bridgesWords(HintExplanation hint) {
  final args = hint.args;
  String at(String row, String column) =>
      'row ${(args[row]! as int) + 1}, column ${(args[column]! as int) + 1}';
  final here = at('row', 'column');
  final there = at('toRow', 'toColumn');
  final line = 'the line from $here to $there';
  if (hint.kind == HintKind.conflict) {
    return HintWords(
      'Mistake',
      'There ${hint.value == 1 ? 'is' : 'are'} ${_bridges(hint.value)} on '
          '$line, more than the solution has'
          '${args['over'] == true ? ', and an island there has more bridges than its number' : ''}. '
          'Take ${hint.value == 1 ? 'it' : 'one or both'} off before you go on.',
    );
  }
  final atLeast = args['atLeast']! as int;
  if (hint.technique == 'bridges.beyond') {
    return HintWords(
      'Harder step',
      'The next step needs a pattern that this hint does not explain. The '
          'solution has ${_bridges(atLeast)} on $line.',
    );
  }
  if (hint.technique == 'bridges.cut') {
    return HintWords(
      'Only link',
      'All islands must be connected, and $line is the only one still open '
          'between the highlighted islands on one side and the rest. So it '
          'must have at least ${_bridges(atLeast)}.',
    );
  }
  final need = args['need']! as int;
  final others = args['others']! as int;
  final limits = switch (hint.technique) {
    'bridges.count' =>
      'A line holds two; a full island or a crossing bridge closes it.',
    'bridges.capacity' =>
      'A line also takes no more than the island at its other end still '
          'needs, and two 1s are never joined, nor two 2s twice, as the pair '
          'would be cut off.',
    _ =>
      'A line also takes no bridges that would finish a group of islands cut '
          'off from the rest, counting the neighbours\' numbers too.',
  };
  return HintWords(
    switch (hint.technique) {
      'bridges.count' => 'Island count',
      'bridges.capacity' => 'Neighbour limits',
      _ => 'Closed group',
    },
    'The ${args['number']} at $here needs $need more. '
    '${others == 0 ? 'Its other lines can take none' : 'Its other lines can take at most $others more'}. '
    '$limits So the line to $there must have at least ${_bridges(atLeast)}.',
  );
}

HintWords _minesWords(HintExplanation hint) {
  final args = hint.args;
  final size = args['size']! as int;
  final place = hintPlace(hint.cell, size);
  final verdict = hint.value == 1 ? 'is a mine' : 'is safe';
  if (hint.kind == HintKind.conflict) {
    final number = args['number'];
    return HintWords(
      'Mistake',
      'There is no mine under the flag in $place. '
          '${number == null ? '' : 'The highlighted $number next to it has too many flags and mines around it. '}'
          'Remove the flag before you go on.',
    );
  }
  if (hint.technique == 'mines.beyond') {
    return HintWords(
      'Harder step',
      'The next step needs a pattern that this hint does not explain. In the '
          'solution, $place has no mine.',
    );
  }
  if (hint.technique == 'mines.single') {
    final at = hintPlace(args['at']! as int, size);
    final number = 'The ${args['number']} in $at';
    final found = args['found']! as int;
    final covered = args['covered']! as int;
    final known = found == 1 ? '1 known mine' : '$found known mines';
    return HintWords(
      'One number',
      hint.value == 0
          ? '$number already touches $known (strongly highlighted), so no '
                'other cell around it has one. So $place is safe.'
          : '$number touches '
                '${found == 0 ? '' : '$known (strongly highlighted) and '}'
                'exactly $covered ${found == 0 ? '' : 'other '}covered '
                'cell${covered == 1 ? '' : 's'}, so each of those is a mine, '
                'including $place.',
    );
  }
  final total = hint.technique == 'mines.total';
  return HintWords(
    switch (hint.technique) {
      'mines.pair' => 'Two numbers',
      'mines.triple' => 'Three numbers',
      'mines.total' => 'Mines left',
      _ => 'Numbers together',
    },
    'Try every way of placing mines in cells that are not open, so that '
    '${total ? 'the board has ${args['total']} mines in all, ' : ''}'
    'the strongly highlighted numbers are right and any strongly highlighted '
    'mines stay. In every one of them, $place $verdict.',
  );
}

HintWords hintWords(HintExplanation hint) {
  if (hint.technique.startsWith('mines.')) return _minesWords(hint);
  if (hint.technique.startsWith('bridges.')) return _bridgesWords(hint);
  final args = hint.args;
  final size = (args['size'] as int?) ?? 1;
  final place = hintPlace(hint.cell, size);
  final symbol = _symbol(hint.technique, hint.value);
  final crown = symbol == 'crown';
  switch (hint.technique) {
    case 'lightsout.shortest':
      return HintWords(
        'Shortest way',
        'The light in $place is part of a shortest way to finish from this '
            'board. This hint added 2 moves.',
      );
    case 'conflict':
      final entry = crown ? 'The crown' : 'The $symbol';
      return HintWords(
        'Mistake',
        args['clash'] == true
            ? '$entry in $place breaks a rule together with the highlighted '
                  'cells. Erase it or change it before you go on.'
            : args['clash'] == false
            ? '$entry in $place breaks no rule yet, but it does not fit the '
                  'solution of this puzzle. Erase it or change it before you '
                  'go on.'
            : '$entry in $place does not fit the solution of this puzzle. '
                  'Erase it or change it before you go on.',
      );
    case 'sudoku.nakedSingle':
      return HintWords(
        'Naked single',
        'The cell in $place sees every digit except $symbol in its row, '
            'column and box (the cells holding them are strongly '
            'highlighted), so it must be $symbol.',
      );
    case 'sudoku.hiddenSingle':
      final unit = _unit(args);
      return HintWords(
        'Hidden single',
        hint.evidence.isEmpty
            ? 'The $symbol of $unit has to go in the one empty cell left, '
                  '$place.'
            : 'In $unit, the $symbol can only go in $place: every other '
                  'empty cell there already sees a $symbol (strongly highlighted).',
      );
    case 'sudoku.pointing':
    case 'sudoku.claiming':
    case 'sudoku.nakedPair':
    case 'sudoku.nakedTriple':
      final digits = '${args['digits']}';
      final pair = hint.technique.endsWith('Pair');
      final single = hint.technique.endsWith('ing');
      final what = switch (hint.technique) {
        'sudoku.pointing' =>
          'In the lightly highlighted box the $digits can only go in the '
              'strongly highlighted cells, which share one line, so no other '
              'cell of that line can hold it.',
        'sudoku.claiming' =>
          'In the lightly highlighted line the $digits can only go in the '
              'strongly highlighted cells, which share one box, so no other '
              'cell of that box can hold it.',
        _ =>
          'The strongly highlighted cells can only hold '
              '${pair ? 'two' : 'three'} digits between them ($digits), so no '
              'other cell of the lightly highlighted group can hold '
              '${pair ? 'either' : 'any'} of them.',
      };
      final n = hint.eliminated.length;
      return HintWords(
        _methods[hint.technique.substring(7)]!,
        '$what So this step removes ${single ? 'it as an option' : 'them as options'} '
        'from $n cell${n == 1 ? '' : 's'} (lightly highlighted). This '
        'pattern only rules options out. The selected cell, $place, is where '
        'the solver\'s chain of steps ends up: Fill it in places $symbol '
        'there.',
      );
    case 'sudoku.beyond':
    case 'crowns.beyond':
      return HintWords(
        'Harder step',
        'The next step needs a pattern that this hint does not explain. '
            'The solution has ${crown ? 'a crown' : 'a $symbol'} in $place.',
      );
    case 'crowns.confinement':
      final unit = _unit(args);
      return HintWords(
        _methods['confinement']!,
        'A crown of $unit has to go in one of the strongly highlighted '
        'cells, its only open ones, and every one of them shares a row, '
        'column or region with, or touches, each cell outside $unit that '
        'loses its crown option (lightly highlighted). So no crown goes in '
        'those cells. This pattern only rules cells out. The selected cell, '
        '$place, is where the solver\'s chain of steps ends up: Fill it in '
        'places a crown there.',
      );
    case 'crowns.group':
      final kind = args['unit']! as String;
      final other = args['other']! as String;
      String names(String kind, String list) => [
        for (final i in list.split(','))
          kind == 'region'
              ? 'region ${String.fromCharCode(65 + int.parse(i))}'
              : '$kind ${int.parse(i) + 1}',
      ].join(', ');
      return HintWords(
        _methods['group']!,
        'The crowns of ${names(kind, '${args['indices']}')} can only go in the '
        'strongly highlighted cells, which lie in '
        '${names(other, '${args['otherIndices']}')}, one crown in each. So '
        'no other open cell of those (lightly highlighted) holds a crown, and '
        'this step rules it out there. This pattern only rules cells out. '
        'The selected cell, $place, is where the solver\'s chain of steps '
        'ends up: Fill it in places a crown there.',
      );
    case 'takuzu.pairs':
      final unit = _unit(args);
      final other = '${(1 - (hint.value - 1))}';
      return HintWords(
        _takuzuTitles['pairs']!,
        '$unit has two $other next to each other (strongly highlighted), and three '
        'equal symbols may not be in a row. So $place must be $symbol.',
      );
    case 'takuzu.sandwich':
      final unit = _unit(args);
      final other = '${(1 - (hint.value - 1))}';
      return HintWords(
        _takuzuTitles['sandwich']!,
        '$unit has a $other on each side of $place (strongly highlighted), '
        'and three equal symbols may not be in a row. So $place must be '
        '$symbol.',
      );
    case 'takuzu.balance':
      final unit = _unit(args);
      final other = '${(1 - (hint.value - 1))}';
      return HintWords(
        _takuzuTitles['balance']!,
        '$unit already has all its ${size ~/ 2} $other (strongly highlighted), and '
        'each symbol must appear ${size ~/ 2} times. So every empty '
        'cell left in it, including $place, is $symbol.',
      );
    case 'takuzu.uniqueLines':
      final unit = _unit(args);
      final kind = args['unit']! as String;
      final twin = '$kind ${(args['twin']! as int) + 1}';
      return HintWords(
        _takuzuTitles['uniqueLines']!,
        '$unit has two empty cells left, which must hold one 0 and one 1. '
        'Filling $place the other way round would make $unit identical to '
        '$twin (strongly highlighted), and no two ${kind}s may be the same. '
        'So $place must be $symbol.',
      );
    case 'takuzu.elimination':
      final unit = _unit(args);
      final other = '${(1 - (hint.value - 1))}';
      return HintWords(
        _takuzuTitles['elimination']!,
        'If $place were $other, $unit would have all its $other, so every '
        'empty cell left would have to be $symbol, and $unit would then have '
        'three equal symbols in a row. That is not allowed, so $place must be '
        '$symbol.',
      );
    case 'crowns.single':
      final unit = _unit(args);
      return HintWords(
        _methods['single']!,
        'Every other cell of $unit is ruled out by a crown (strongly highlighted) '
        'that shares its row, column or region, or touches it. So the '
        'crown of $unit goes in $place.',
      );
    case 'solution':
      return HintWords(
        'Solution',
        'Logic finds no further step here. In the solution, $place holds '
            '${crown ? 'a crown' : symbol}.',
      );
    default:
      return HintWords(
        '${args['label'] ?? 'Hint'}',
        'The logic solver can fill $place.',
      );
  }
}
