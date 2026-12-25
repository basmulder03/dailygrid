/// The words of an explained hint. Those of Mines, Bridges and the Crowns
/// patterns are still English, here.
///
/// Everything is chosen by [HintExplanation.technique] and its args, never by
/// the board.
library;

import '../core/crowns.dart';
import '../core/hint.dart';
import '../core/sudoku.dart';
import '../core/takuzu.dart';
import '../l10n/gen/app_localizations.dart';

class HintWords {
  const HintWords(this.title, this.body);

  final String title;
  final String body;

  /// What a screen reader says.
  String get spoken => '$title. $body';
}

/// The localised name of the solver technique whose English label is [label].
/// A label of no technique is kept.
String techniqueLabel(AppLocalizations l10n, String label) {
  if (label == 'Solution') return l10n.hintSolutionTitle;
  final names = {
    for (final t in SudokuTechnique.values) t.label: t.name,
    for (final t in TakuzuTechnique.values) t.label: t.name,
    for (final t in CrownsTechnique.values) t.label: t.name,
  };
  final name = names[label];
  return name == null ? label : l10n.techniqueName(name);
}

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

HintWords hintWords(AppLocalizations l10n, HintExplanation hint) {
  if (hint.technique.startsWith('mines.')) return _minesWords(hint);
  if (hint.technique.startsWith('bridges.')) return _bridgesWords(hint);
  final args = hint.args;
  final size = (args['size'] as int?) ?? 1;
  final place = l10n.hintPlace(hint.cell ~/ size + 1, hint.cell % size + 1);
  final symbol = _symbol(hint.technique, hint.value);
  // Only the Takuzu and unit hints read these.
  final other = '${1 - (hint.value - 1)}';
  final unit = args['unit'] as String? ?? '';
  final index = args['index'] as int? ?? 0;
  final name = unit == 'region'
      ? String.fromCharCode(65 + index)
      : '${index + 1}';
  switch (hint.technique) {
    case 'lightsout.shortest':
      return HintWords(l10n.hintShortestTitle, l10n.hintShortestBody(place));
    case 'conflict':
      final clash = switch (args['clash']) {
        true => 'yes',
        false => 'no',
        _ => 'unknown',
      };
      return HintWords(
        l10n.hintMistakeTitle,
        l10n.hintConflictBody(symbol, clash, place),
      );
    case 'sudoku.nakedSingle':
      return HintWords(
        l10n.techniqueName('nakedSingle'),
        l10n.hintNakedSingleBody(place, symbol),
      );
    case 'sudoku.hiddenSingle':
      return HintWords(
        l10n.techniqueName('hiddenSingle'),
        hint.evidence.isEmpty
            ? l10n.hintLastCellBody(unit, name, symbol, place)
            : l10n.hintHiddenSingleBody(unit, name, symbol, place),
      );
    case 'sudoku.pointing':
    case 'sudoku.claiming':
    case 'sudoku.nakedPair':
    case 'sudoku.nakedTriple':
      final technique = hint.technique.substring(7);
      return HintWords(
        l10n.techniqueName(technique),
        l10n.hintEliminationBody(
          technique,
          '${args['digits']}',
          hint.eliminated.length,
          place,
          symbol,
        ),
      );
    case 'sudoku.beyond':
    case 'crowns.beyond':
      return HintWords(
        l10n.hintHarderTitle,
        l10n.hintHarderBody(symbol, place),
      );
    case 'crowns.confinement':
      final of = _unit(args);
      return HintWords(
        l10n.techniqueName('confinement'),
        'A crown of $of has to go in one of the strongly highlighted '
        'cells, its only open ones, and every one of them shares a row, '
        'column or region with, or touches, each cell outside $of that '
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
        l10n.techniqueName('group'),
        'The crowns of ${names(kind, '${args['indices']}')} can only go in the '
        'strongly highlighted cells, which lie in '
        '${names(other, '${args['otherIndices']}')}, one crown in each. So '
        'no other open cell of those (lightly highlighted) holds a crown, and '
        'this step rules it out there. This pattern only rules cells out. '
        'The selected cell, $place, is where the solver\'s chain of steps '
        'ends up: Fill it in places a crown there.',
      );
    case 'takuzu.pairs':
      return HintWords(
        l10n.techniqueName('pairs'),
        l10n.hintTakuzuPairsBody(unit, name, other, place, symbol),
      );
    case 'takuzu.sandwich':
      return HintWords(
        l10n.techniqueName('sandwich'),
        l10n.hintTakuzuSandwichBody(unit, name, other, place, symbol),
      );
    case 'takuzu.balance':
      return HintWords(
        l10n.techniqueName('balance'),
        l10n.hintTakuzuBalanceBody(unit, name, size ~/ 2, other, place, symbol),
      );
    case 'takuzu.uniqueLines':
      return HintWords(
        l10n.techniqueName('uniqueLines'),
        l10n.hintTakuzuUniqueBody(
          unit,
          name,
          (args['twin']! as int) + 1,
          place,
          symbol,
        ),
      );
    case 'takuzu.elimination':
      return HintWords(
        l10n.techniqueName('elimination'),
        l10n.hintTakuzuEliminationBody(unit, name, other, place, symbol),
      );
    case 'crowns.single':
      final of = _unit(args);
      return HintWords(
        l10n.techniqueName('single'),
        'Every other cell of $of is ruled out by a crown (strongly highlighted) '
        'that shares its row, column or region, or touches it. So the '
        'crown of $of goes in $place.',
      );
    case 'solution':
      return HintWords(
        l10n.hintSolutionTitle,
        l10n.hintSolutionBody(symbol, place),
      );
    default:
      final label = args['label'] as String?;
      return HintWords(
        label == null ? l10n.techniqueName('') : techniqueLabel(l10n, label),
        l10n.hintLogicBody(place),
      );
  }
}
