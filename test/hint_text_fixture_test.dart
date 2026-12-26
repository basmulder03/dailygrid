/// The website words its hints like the app. This renders hint_text.dart for
/// hints of real past days (and hand-made ones for wordings those may not
/// reach) into the fixture that site/src/app/hints/hint-text.spec.ts checks.
/// After a change of wording, rewrite it in `tool/dev.sh shell` with
/// `flutter test --dart-define=UPDATE_HINTS=true test/hint_text_fixture_test.dart`.
library;

import 'dart:convert';
import 'dart:io';

import 'package:dailygrid/core/calendar_date.dart';
import 'package:dailygrid/core/crowns.dart';
import 'package:dailygrid/core/hint.dart';
import 'package:dailygrid/core/lights_out.dart';
import 'package:dailygrid/core/puzzle.dart';
import 'package:dailygrid/core/sudoku.dart';
import 'package:dailygrid/core/takuzu.dart';
import 'package:dailygrid/l10n/gen/app_localizations.dart';
import 'package:dailygrid/ui/hint_text.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../site/dart/api.dart';

const _update = bool.fromEnvironment('UPDATE_HINTS');
const _path = 'site/src/app/hints/hint-text.fixture.json';
const _kinds = ['lightsout', 'sudoku', 'takuzu', 'crowns', 'bridges', 'mines'];
const _conflicts = ['conflict', 'bridges.conflict', 'mines.flag'];
const _firstDay = CalendarDate(2026, 12, 1);
const _days = 24;
const _today = CalendarDate(2027, 1, 1);

final _l10n = lookupAppLocalizations(const Locale('en'));

/// The engine's JSON of a hint, as the app's explanation.
HintExplanation _explanation(Map<String, Object?> hint) {
  final technique = hint['technique'] as String?;
  return HintExplanation(
    technique: technique ?? 'lightsout.shortest',
    kind: _conflicts.contains(technique) ? HintKind.conflict : HintKind.place,
    cell: hint['cell']! as int,
    value: hint['value']! as int,
    evidence: (hint['evidence']! as List).cast<int>(),
    eliminated: (hint['eliminated']! as List).cast<int>(),
    args: technique == null
        ? const {'size': lightsOutSize}
        : (hint['args']! as Map).cast<String, Object>(),
  );
}

/// A hint in the engine's JSON, for a wording.
Map<String, Object?> _hand(
  String technique, {
  int value = 2,
  Map<String, Object> args = const {},
  bool evidence = true,
  int eliminated = 0,
}) => {
  'technique': technique,
  'cell': 13,
  'value': value,
  'focus': <int>[],
  'evidence': [if (evidence) 0],
  'eliminated': List.generate(eliminated, (i) => i),
  'args': {'size': 6, ...args},
};

Iterable<Map<String, Object?>> _handMade() sync* {
  for (final clash in [true, false, null]) {
    yield _hand('conflict', args: {'clash': ?clash});
    yield _hand('conflict', args: {'clash': ?clash, 'puzzle': 'takuzu'});
    yield _hand(
      'conflict',
      value: 1,
      args: {'clash': ?clash, 'puzzle': 'crowns'},
    );
  }
  yield _hand('solution');
  for (final label in [
    for (final t in SudokuTechnique.values) t.label,
    for (final t in TakuzuTechnique.values) t.label,
    for (final t in CrownsTechnique.values) t.name,
    'solution',
    'hint',
    'Something else',
    null,
  ]) {
    yield _hand('logic', args: {'label': ?label});
  }
  yield _hand('sudoku.nakedSingle');
  for (final unit in ['row', 'column', 'box']) {
    for (final evidence in [true, false]) {
      yield _hand(
        'sudoku.hiddenSingle',
        args: {'unit': unit, 'index': 1},
        evidence: evidence,
      );
    }
  }
  for (final step in ['pointing', 'claiming', 'nakedPair', 'nakedTriple']) {
    for (final count in [1, 2]) {
      yield _hand('sudoku.$step', args: {'digits': '1, 2'}, eliminated: count);
    }
  }
  yield _hand('sudoku.beyond');
  for (final technique in TakuzuTechnique.values) {
    for (final unit in ['row', 'column']) {
      yield _hand(
        'takuzu.${technique.name}',
        args: {'unit': unit, 'index': 1, 'twin': 3},
      );
    }
  }
  yield* _handMadeCrowns();
  yield* _handMadeMines();
  yield* _handMadeBridges();
}

Iterable<Map<String, Object?>> _handMadeCrowns() sync* {
  yield _hand('crowns.beyond', value: 1);
  const units = ['row', 'column', 'region'];
  for (final unit in units) {
    for (final technique in ['single', 'confinement']) {
      yield _hand(
        'crowns.$technique',
        value: 1,
        args: {'unit': unit, 'index': 1},
      );
    }
    for (final indices in ['0,2', '1,3,4']) {
      yield _hand(
        'crowns.group',
        value: 1,
        args: {
          'unit': unit,
          'indices': indices,
          'other': units[(units.indexOf(unit) + 1) % 3],
          'otherIndices': indices,
        },
      );
    }
  }
}

Iterable<Map<String, Object?>> _handMadeMines() sync* {
  yield _hand('mines.flag', value: 1);
  yield _hand('mines.flag', value: 1, args: {'number': 2});
  yield _hand('mines.beyond', value: 0);
  for (final found in [0, 1, 2]) {
    for (final covered in [1, 2]) {
      for (final value in [0, 1]) {
        yield _hand(
          'mines.single',
          value: value,
          args: {'at': 7, 'number': 3, 'found': found, 'covered': covered},
        );
      }
    }
  }
  for (final technique in ['pair', 'triple', 'chain', 'total']) {
    for (final value in [0, 1]) {
      for (final total in [1, 2]) {
        yield _hand('mines.$technique', value: value, args: {'total': total});
      }
    }
  }
}

Iterable<Map<String, Object?>> _handMadeBridges() sync* {
  const line = <String, Object>{
    'row': 0,
    'column': 1,
    'toRow': 0,
    'toColumn': 4,
  };
  for (final count in [1, 2]) {
    for (final over in [true, false]) {
      yield _hand(
        'bridges.conflict',
        value: count,
        args: {...line, 'over': over},
      );
    }
    for (final technique in ['beyond', 'cut']) {
      yield _hand('bridges.$technique', args: {...line, 'atLeast': count});
    }
    for (final technique in ['count', 'capacity', 'group']) {
      for (final others in [0, 2]) {
        yield _hand(
          'bridges.$technique',
          args: {
            ...line,
            'atLeast': count,
            'number': 5,
            'need': 3,
            'others': others,
          },
        );
      }
    }
  }
}

String _fixture() {
  final cases = <Map<String, Object?>>[];
  final seen = <String>{};
  void add(String source, Map<String, Object?> hint) {
    final words = hintWords(_l10n, _explanation(hint));
    // One case per sentence, whatever its numbers. A conflict's puzzle decides
    // which number it says.
    final puzzle = (hint['args'] as Map?)?['puzzle'];
    final shape = '${words.title}|${words.body}'.replaceAll(
      RegExp(r'\d+'),
      '#',
    );
    if (!seen.add('${hint['technique']}|$puzzle|$shape')) return;
    cases.add({
      'source': source,
      'hint': hint,
      'title': words.title,
      'body': words.body,
    });
  }

  for (var day = 0; day < _days; day++) {
    final date = _firstDay.addDays(day);
    for (final kind in _kinds) {
      for (final difficulty in Difficulty.values) {
        final answer = handle({
          'op': 'walkthrough',
          'kind': kind,
          'date': '$date',
          'difficulty': difficulty.name,
        }, today: _today);
        final ok = (jsonDecode(jsonEncode(answer)) as Map)['ok'] as Map;
        for (final step in ok['steps'] as List) {
          add(
            '$kind $date ${difficulty.name}',
            ((step as Map)['hint'] as Map).cast<String, Object?>(),
          );
        }
      }
    }
  }
  for (final hint in _handMade()) {
    add('hand-made', hint);
  }
  return '${const JsonEncoder.withIndent('  ').convert(cases)}\n';
}

void main() {
  test('the website\'s hint fixture is what hint_text.dart says', () {
    final fixture = _fixture();
    final file = File(_path);
    if (_update) file.writeAsStringSync(fixture);
    expect(
      file.readAsStringSync(),
      fixture,
      reason:
          'rewrite the fixture, then update site/src/app/hints/hint-text.ts',
    );
  });
}
