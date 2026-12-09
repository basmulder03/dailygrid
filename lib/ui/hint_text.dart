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

HintWords hintWords(HintExplanation hint) {
  final args = hint.args;
  final size = (args['size'] as int?) ?? 1;
  final place = hintPlace(hint.cell, size);
  final symbol = _symbol(hint.technique, hint.value);
  final crown = symbol == 'crown';
  switch (hint.technique) {
    case 'conflict':
      final entry = crown ? 'The crown' : 'The $symbol';
      return HintWords(
        'Mistake',
        args['clash'] == true
            ? '$entry in $place breaks a rule together with the highlighted '
                  'cells. Erase it or change it before you go on.'
            : '$entry in $place breaks no rule yet, but it does not fit the '
                  'solution of this puzzle. Erase it or change it before you '
                  'go on.',
      );
    case 'sudoku.nakedSingle':
      return HintWords(
        'Naked single',
        'The cell in $place sees every digit except $symbol in its row, '
            'column and box (highlighted), so it must be $symbol.',
      );
    case 'sudoku.hiddenSingle':
      final unit = _unit(args);
      return HintWords(
        'Hidden single',
        hint.evidence.isEmpty
            ? 'The $symbol of $unit has to go in the one empty cell left, '
                  '$place.'
            : 'In $unit, the $symbol can only go in $place: every other '
                  'empty cell there already sees a $symbol (highlighted).',
      );
    case 'sudoku.advanced':
    case 'crowns.advanced':
      final method = _methods[args['method']] ?? 'Logic';
      return HintWords(
        method,
        'This takes a harder technique than looking at the cells around it. '
        '$method rules out the other possibilities, so $place gets '
        '${crown ? 'the crown' : 'the $symbol'}. The highlighted cells '
        'are the ones it sees.',
      );
    case 'takuzu.pairs':
      final unit = _unit(args);
      final other = '${(1 - (hint.value - 1))}';
      return HintWords(
        _takuzuTitles['pairs']!,
        '$unit has two $other next to each other (highlighted), and three '
        'equal symbols may not be in a row. So $place must be $symbol.',
      );
    case 'takuzu.sandwich':
      final unit = _unit(args);
      final other = '${(1 - (hint.value - 1))}';
      return HintWords(
        _takuzuTitles['sandwich']!,
        '$unit has a $other on both sides of $place (highlighted), and three '
        'equal symbols may not be in a row. So it must be $symbol.',
      );
    case 'takuzu.balance':
      final unit = _unit(args);
      final other = '${(1 - (hint.value - 1))}';
      return HintWords(
        _takuzuTitles['balance']!,
        '$unit already has all its ${size ~/ 2} $other (highlighted), and '
        'each symbol must appear ${size ~/ 2} times. So every empty '
        'cell left in it, including $place, is $symbol.',
      );
    case 'takuzu.uniqueLines':
      final unit = _unit(args);
      final kind = args['unit']! as String;
      final twin = '$kind ${(args['twin']! as int) + 1}';
      return HintWords(
        _takuzuTitles['uniqueLines']!,
        '$unit has two cells left, one 0 and one 1. Filling $place the other '
        'way round would make it identical to $twin (highlighted), and '
        'no two ${kind}s may be the same. So it must be $symbol.',
      );
    case 'takuzu.elimination':
      final unit = _unit(args);
      final other = '${(1 - (hint.value - 1))}';
      return HintWords(
        _takuzuTitles['elimination']!,
        'If $place were $other, $unit would have all its $other and every '
        'empty cell left would be $symbol, three in a row. That is not '
        'allowed, so $place must be $symbol.',
      );
    case 'crowns.single':
      final unit = _unit(args);
      return HintWords(
        _methods['single']!,
        'Every other cell of $unit is ruled out by a crown (highlighted) '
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
