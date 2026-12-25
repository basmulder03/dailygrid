/// What the rivals of the cast are called on this device (issue #45).
library;

import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/cast.dart';

const _key = 'rivals|names|v1';

/// The names to draw from; none is one of the engines' own rivals. Stored names
/// are kept as text, so this list may change.
const List<String> castNamePool = [
  'Alex', 'Ari', 'Ash', 'Avery', 'Bailey', 'Blair', 'Briar', //
  'Brook', 'Casey', 'Charlie', 'Cody', 'Dakota', 'Devon', 'Drew', 'Eden',
  'Ellis', 'Emery', 'Finley', 'Frankie', 'Gray', 'Harper', 'Hayden', 'Indy',
  'Jamie', 'Jess', 'Jordan', 'Jules', 'Kai', 'Kit', 'Lane', 'Lee',
  'Linden', 'Logan', 'Lou', 'Marlo', 'Micah', 'Morgan', 'Nico', 'Noor',
  'Nova', 'Oakley', 'Parker', 'Quinn', 'Reese', 'Remy', 'Riley', 'River',
  'Robin', 'Rory', 'Rowan', 'Sage', 'Sam', 'Sasha', 'Shay', 'Sky',
  'Taylor', 'Toby', 'Wren', 'Zion',
];

/// The names where none were drawn for the device, as in tests.
final List<String> defaultCastNames = List.unmodifiable(
  castNamePool.take(castProfiles.length),
);

/// The stored names by cast slot, or newly drawn and stored ones if there are
/// none or they are not valid.
Future<List<String>> loadCastNames(
  SharedPreferences prefs,
  Random random,
) async {
  final stored = _decode(prefs.get(_key));
  if (stored != null) return stored;
  final names = ([
    ...castNamePool,
  ]..shuffle(random)).sublist(0, castProfiles.length);
  await prefs.setString(_key, jsonEncode(names));
  return names;
}

List<String>? _decode(Object? value) {
  if (value is! String) return null;
  try {
    final json = jsonDecode(value);
    if (json is! List ||
        json.length != castProfiles.length ||
        json.any((name) => name is! String || name.isEmpty) ||
        json.toSet().length != json.length) {
      return null;
    }
    return List<String>.from(json);
  } on FormatException {
    return null;
  }
}
