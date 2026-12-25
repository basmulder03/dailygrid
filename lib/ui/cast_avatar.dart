import 'package:flutter/material.dart';

import 'accents.dart';

/// The avatar fills by cast slot: all pale, so that [accentInk] reads on them
/// in both themes.
const castColors = [
  Color(0xFFFFB3A1),
  Color(0xFFFFC98B),
  Color(0xFFFFE27A),
  Color(0xFFD3E88A),
  Color(0xFFA8DDB5),
  Color(0xFF8FE0D6),
  Color(0xFFA5D8F3),
  Color(0xFFB6C7FF),
  Color(0xFFCDBBFF),
  Color(0xFFE9B8F2),
  Color(0xFFFFBBD8),
  Color(0xFFD9C7B0),
];

/// A rival of the cast as a coloured circle with their initial. Decoration
/// only: the name stands beside it.
class CastAvatar extends StatelessWidget {
  const CastAvatar({super.key, required this.slot, required this.name});

  final int slot;
  final String name;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CircleAvatar(
      radius: 16,
      backgroundColor: castColors[slot],
      foregroundColor: accentInk(Theme.of(context).brightness),
      // The circle does not grow, so neither does the initial.
      child: Text(name.characters.first, textScaler: TextScaler.noScaling),
    ),
  );
}
