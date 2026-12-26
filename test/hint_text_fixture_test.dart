/// The website words its hints like the app. This renders hint_text.dart for
/// hints of real past days (and hand-made ones for wordings those may not
/// reach) into the fixture that site/src/app/hints/hint-text.spec.ts checks.
/// After a change of wording, rewrite it in `tool/dev.sh shell` with
/// `flutter test --dart-define=UPDATE_HINTS=true test/hint_text_fixture_test.dart`.
library;

import 'dart:convert';
import 'dart:io';

import 'package:dailygrid/core/calendar_date.dart';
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
const _kinds = ['lightsout', 'sudoku', 'takuzu'];
const _firstDay = CalendarDate(2026, 12, 1);
const _days = 24;
const _today = CalendarDate(2027, 1, 1);

final _l10n = lookupAppLocalizations(const Locale('en'));

/// The engine's JSON of a hint, as the app's explanation.
HintExplanation _explanation(Map<String, Object?> hint) {
  final technique = hint['technique'] as String?;
  return HintExplanation(
    technique: technique ?? 'lightsout.shortest',
    kind: technique == 'conflict' ? HintKind.conflict : HintKind.place,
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
  }
  yield _hand('solution');
  for (final label in [
    for (final t in SudokuTechnique.values) t.label,
    for (final t in TakuzuTechnique.values) t.label,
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
}

String _fixture() {
  final cases = <Map<String, Object?>>[];
  final seen = <String>{};
  void add(String source, Map<String, Object?> hint) {
    final words = hintWords(_l10n, _explanation(hint));
    // One case per sentence, whatever its numbers.
    final shape = '${words.title}|${words.body}'.replaceAll(
      RegExp(r'\d+'),
      '#',
    );
    if (!seen.add('${hint['technique']}|$shape')) return;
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
