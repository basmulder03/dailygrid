/// The words of an explained hint.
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

/// The localised name of the technique of a `GridHint`: an enum name for Crowns,
/// the solver's English label for Sudoku and Takuzu (their files are frozen).
/// Anything else is kept.
String techniqueLabel(AppLocalizations l10n, String label) {
  if (label == 'solution') return l10n.hintSolutionTitle;
  // What the rules call a filled hint; no technique, so the ARB's "Hint".
  if (label == 'hint') return l10n.techniqueName('');
  final names = {
    for (final t in SudokuTechnique.values) t.label: t.name,
    for (final t in TakuzuTechnique.values) t.label: t.name,
    for (final t in CrownsTechnique.values) t.name: t.name,
  };
  final name = names[label];
  return name == null ? label : l10n.techniqueName(name);
}

/// "row 3, column 4" for [cell] of a grid [size] across.
String hintPlace(AppLocalizations l10n, int cell, int size) =>
    l10n.hintPlace(cell ~/ size + 1, cell % size + 1);

/// The symbol [value] of the puzzle with the id [puzzle].
String _symbol(String puzzle, int value) {
  if (puzzle == 'takuzu') return '${value - 1}';
  if (puzzle == 'crowns') return 'crown';
  return '$value';
}

/// The number of a row or column, or the letter of a region.
String _unitName(String unit, int index) =>
    unit == 'region' ? String.fromCharCode(65 + index) : '${index + 1}';

/// Two or three units of one kind; [indices] is "0,2".
String _units(AppLocalizations l10n, String unit, String indices) {
  final names = [
    for (final i in indices.split(',')) _unitName(unit, int.parse(i)),
  ];
  return l10n.hintCrownsUnits(
    unit,
    names.length,
    names[0],
    names[1],
    names.length > 2 ? names[2] : '',
  );
}

/// Bridges hints are about a line between two islands, not a cell.
HintWords _bridgesWords(AppLocalizations l10n, HintExplanation hint) {
  final args = hint.args;
  String at(String row, String column) =>
      l10n.hintPlace((args[row]! as int) + 1, (args[column]! as int) + 1);
  final here = at('row', 'column');
  final there = at('toRow', 'toColumn');
  if (hint.kind == HintKind.conflict) {
    return HintWords(
      l10n.hintMistakeTitle,
      l10n.hintBridgesConflictBody(
        args['over'] == true ? 'yes' : 'no',
        hint.value,
        here,
        there,
      ),
    );
  }
  final atLeast = args['atLeast']! as int;
  if (hint.technique == 'bridges.beyond') {
    return HintWords(
      l10n.hintHarderTitle,
      l10n.hintBridgesBeyondBody(atLeast, here, there),
    );
  }
  if (hint.technique == 'bridges.cut') {
    return HintWords(
      l10n.hintOnlyLinkTitle,
      l10n.hintBridgesCutBody(atLeast, here, there),
    );
  }
  final (title, body) = switch (hint.technique) {
    'bridges.count' => (l10n.hintIslandCountTitle, l10n.hintBridgesCountBody),
    'bridges.capacity' => (
      l10n.hintNeighbourLimitsTitle,
      l10n.hintBridgesCapacityBody,
    ),
    _ => (l10n.hintClosedGroupTitle, l10n.hintBridgesGroupBody),
  };
  return HintWords(
    title,
    body(
      args['number']! as int,
      here,
      args['need']! as int,
      args['others']! as int,
      there,
      atLeast,
    ),
  );
}

HintWords _minesWords(AppLocalizations l10n, HintExplanation hint) {
  final args = hint.args;
  final size = args['size']! as int;
  final place = hintPlace(l10n, hint.cell, size);
  if (hint.kind == HintKind.conflict) {
    return HintWords(
      l10n.hintMistakeTitle,
      l10n.hintMinesFlagBody('${args['number'] ?? 'none'}', place),
    );
  }
  if (hint.technique == 'mines.beyond') {
    return HintWords(l10n.hintHarderTitle, l10n.hintMinesBeyondBody(place));
  }
  if (hint.technique == 'mines.single') {
    final at = hintPlace(l10n, args['at']! as int, size);
    final number = args['number']! as int;
    final found = args['found']! as int;
    return HintWords(
      l10n.hintOneNumberTitle,
      hint.value == 0
          ? l10n.hintMinesSingleSafeBody(number, at, found, place)
          : l10n.hintMinesSingleMineBody(
              number,
              at,
              found,
              args['covered']! as int,
              place,
            ),
    );
  }
  final counted = hint.technique == 'mines.total';
  return HintWords(
    switch (hint.technique) {
      'mines.pair' => l10n.hintTwoNumbersTitle,
      'mines.triple' => l10n.hintThreeNumbersTitle,
      'mines.total' => l10n.hintMinesLeftTitle,
      _ => l10n.hintNumbersTogetherTitle,
    },
    l10n.hintMinesTryBody(
      counted ? 'yes' : 'no',
      hint.value == 1 ? 'mine' : 'safe',
      counted ? args['total']! as int : 0,
      place,
    ),
  );
}

HintWords hintWords(AppLocalizations l10n, HintExplanation hint) {
  if (hint.technique.startsWith('mines.')) return _minesWords(l10n, hint);
  if (hint.technique.startsWith('bridges.')) return _bridgesWords(l10n, hint);
  final args = hint.args;
  final size = (args['size'] as int?) ?? 1;
  final place = hintPlace(l10n, hint.cell, size);
  // A conflict's technique names no puzzle; its args do.
  final puzzle = args['puzzle'] as String? ?? hint.technique.split('.').first;
  final symbol = _symbol(puzzle, hint.value);
  // Only the Takuzu and unit hints read these.
  final other = '${1 - (hint.value - 1)}';
  final unit = args['unit'] as String? ?? '';
  final index = args['index'] as int? ?? 0;
  final name = _unitName(unit, index);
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
      return HintWords(
        l10n.techniqueName('confinement'),
        l10n.hintCrownsConfinementBody(unit, name, place),
      );
    case 'crowns.group':
      return HintWords(
        l10n.techniqueName('group'),
        l10n.hintCrownsGroupBody(
          _units(l10n, unit, '${args['indices']}'),
          _units(l10n, args['other']! as String, '${args['otherIndices']}'),
          place,
        ),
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
      return HintWords(
        l10n.techniqueName('single'),
        l10n.hintCrownsSingleBody(unit, name, place),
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
