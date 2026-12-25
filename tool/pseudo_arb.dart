/// Writes lib/l10n/app_en_XA.arb, the pseudo-locale of
/// test/pseudo_locale_test.dart, from app_en.arb: `dart run tool/pseudo_arb.dart`.
library;

import 'dart:convert';
import 'dart:io';

const _plain = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ';
const _accented = 'áḃċḋéḟġḣíĵḱĺḿńóṕɋŕśṫúṽẃẍýźÁḂĊḊÉḞĠḢÍĴḰĹḾŃÓṔǪŔŚṪÚṼẂẌÝŹ';

/// Every message of [source] accented, about 40% longer and in ⟦markers⟧.
String pseudoArb(String source) {
  final arb = jsonDecode(source) as Map<String, dynamic>;
  return '${const JsonEncoder.withIndent('  ').convert({'@@locale': 'en_XA', for (final MapEntry(:key, :value) in arb.entries)
    if (!key.startsWith('@')) key: '⟦${_Message(value as String).read()}⟧'})}\n';
}

/// Walks an ICU message, changing its literal text only: placeholder names and
/// the keywords of plurals and selects stay as they are.
class _Message {
  _Message(this.text);

  final String text;
  int _at = 0;

  /// Letters still owed to make the text 40% longer, in tenths.
  int _owed = 0;

  String read() {
    final out = StringBuffer();
    while (_at < text.length && text[_at] != '}') {
      if (text[_at] == '{') {
        out.write(_argument());
        continue;
      }
      final char = text[_at++];
      final letter = _plain.indexOf(char);
      _owed += 4;
      if (letter < 0) {
        out.write(char);
      } else {
        out.write(_accented[letter]);
        while (_owed >= 10) {
          out.write(_accented[letter]);
          _owed -= 10;
        }
      }
    }
    return out.toString();
  }

  /// `{name}`, or `{name, plural, key{message} ...}`.
  String _argument() {
    final start = _at;
    final head = RegExp(r'\{\w+(\}|, *\w+,)').matchAsPrefix(text, start)!;
    _at = head.end;
    if (head[1] == '}') return head[0]!;
    final out = StringBuffer(head[0]!);
    final key = RegExp(r'\s*[=\w]+\s*\{');
    for (
      var branch = key.matchAsPrefix(text, _at);
      branch != null;
      branch = key.matchAsPrefix(text, _at)
    ) {
      _at = branch.end;
      out.write('${branch[0]}${read()}}');
      _at++;
    }
    _at++;
    return '$out}';
  }
}

void main() {
  File('lib/l10n/app_en_XA.arb').writeAsStringSync(
    pseudoArb(File('lib/l10n/app_en.arb').readAsStringSync()),
  );
}
