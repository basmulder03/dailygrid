/// How a result places among the rivals. Worked out when shown, never stored.
library;

import 'puzzle.dart';

/// Where [you] stands among [rows], which may include [you]. A tie is neither
/// beaten nor ahead; [ahead] is the closest rival ranking above, if any.
({int beaten, int of, int stars, String? ahead}) placement(
  List<RivalResult> rows,
  RivalResult you,
  Ranking ranking,
) {
  var beaten = 0;
  var of = 0;
  RivalResult? ahead;
  for (final row in rows) {
    if (identical(row, you)) continue;
    of++;
    final order = ranking.compare(row, you);
    if (order > 0) beaten++;
    if (order < 0 && (ahead == null || ranking.compare(row, ahead) >= 0)) {
      ahead = row;
    }
  }
  final stars = beaten * 4 >= of * 3
      ? 3
      : beaten * 2 >= of
      ? 2
      : 1;
  return (beaten: beaten, of: of, stars: stars, ahead: ahead?.name);
}

/// Whether [you] ranks strictly above every one of the [earlier] results, of
/// which there has to be at least one.
bool personalBest(
  RivalResult you,
  Iterable<RivalResult> earlier,
  Ranking ranking,
) => earlier.isNotEmpty && earlier.every((r) => ranking.compare(you, r) < 0);
