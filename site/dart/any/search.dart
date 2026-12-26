/// Backtracking with a node budget, for puzzles a user typed in.
///
/// A variable's domain is a bit mask: bit `v` is set while it can still be `v`.
library;

import 'package:dailygrid/core/lights_out.dart' show bitCount;

class GaveUp implements Exception {
  const GaveUp();
}

/// The nodes all searches of one request may still visit.
class Budget {
  Budget(this.left);

  int left;

  void spend() {
    if (left-- <= 0) throw const GaveUp();
  }
}

/// Removes values that cannot be; false if nothing is left to try. It must
/// reject every complete assignment that is no solution.
typedef Narrow = bool Function(List<int> domains);

/// The first solutions of [domains], up to [limit].
List<List<int>> search(
  List<int> domains,
  Narrow narrow,
  Budget budget, {
  int limit = 2,
}) {
  final found = <List<int>>[];
  void visit(List<int> d) {
    budget.spend();
    if (!narrow(d)) return;
    var at = -1;
    for (var i = 0; i < d.length; i++) {
      if (d[i] == 0) return;
      if (bitCount(d[i]) > 1 && (at < 0 || bitCount(d[i]) < bitCount(d[at]))) {
        at = i;
      }
    }
    if (at < 0) {
      found.add([for (final mask in d) mask.bitLength - 1]);
      return;
    }
    for (var v = 0; found.length < limit && d[at] >> v != 0; v++) {
      if (d[at] & 1 << v != 0) visit(List.of(d)..[at] = 1 << v);
    }
  }

  visit(List.of(domains));
  return found;
}

/// The values of [cells] add up to at least [least] and at most [most].
typedef Sum = ({List<int> cells, int least, int most});

int _low(int mask) => (mask & -mask).bitLength - 1;
int _high(int mask) => mask.bitLength - 1;

/// Narrows by [sums] until nothing changes.
bool narrowSums(List<Sum> sums, List<int> d) {
  var changed = true;
  while (changed) {
    changed = false;
    for (final sum in sums) {
      var low = 0;
      var high = 0;
      for (final cell in sum.cells) {
        low += _low(d[cell]);
        high += _high(d[cell]);
      }
      if (low > sum.most || high < sum.least) return false;
      for (final cell in sum.cells) {
        final from = _low(d[cell]);
        final to = _high(d[cell]);
        var keep = d[cell];
        for (var v = from; v <= to; v++) {
          if (v + high - to < sum.least || v + low - from > sum.most) {
            keep &= ~(1 << v);
          }
        }
        if (keep == d[cell]) continue;
        if (keep == 0) return false;
        d[cell] = keep;
        low += _low(keep) - from;
        high += _high(keep) - to;
        changed = true;
      }
    }
  }
  return true;
}
