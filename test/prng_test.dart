import 'package:dailygrid/core/prng.dart';
import 'package:flutter_test/flutter_test.dart';

// Reference values come from the C reference algorithms, not from this code.
void main() {
  test('FNV-1a 32', () {
    expect(fnv1a32(''), 0x811c9dc5);
    expect(fnv1a32('a'), 0xe40c292c);
    expect(fnv1a32('foobar'), 0xbf9cf968);
  });

  test('splitmix32', () {
    final mix = SplitMix32(0);
    expect(
      [for (var i = 0; i < 4; i++) mix.next()],
      [1684164658, 3653269916, 2939563536, 2141751570],
    );
  });

  test('xoshiro128**', () {
    final random = Xoshiro128.fromState(1, 2, 3, 4);
    expect(
      [for (var i = 0; i < 10; i++) random.nextUint32()],
      [
        11520, 0, 5927040, 70819200, 2031721883, //
        1637235492, 1287239034, 3734860849, 3729100597, 4258142804,
      ],
    );
  });

  test('seeding from a string', () {
    final random = Xoshiro128.fromSeed('dg1|lightsout|v1|2026-12-01|easy');
    expect(
      [for (var i = 0; i < 6; i++) random.nextUint32()],
      [
        464951757,
        4023844033,
        4002457078,
        2615211014,
        2652524612,
        1226804562, //
      ],
    );
  });

  test('mul32 keeps the low 32 bits', () {
    final mask = BigInt.from(0xffffffff);
    final random = Xoshiro128.fromSeed('mul');
    for (var i = 0; i < 1000; i++) {
      final a = random.nextUint32();
      final b = random.nextUint32();
      expect(mul32(a, b), (BigInt.from(a) * BigInt.from(b) & mask).toInt());
    }
  });

  test('nextInt stays in range and rejects the biased draws', () {
    final random = Xoshiro128.fromSeed('range');
    final seen = <int>{for (var i = 0; i < 1000; i++) random.nextInt(7)};
    expect(seen, {0, 1, 2, 3, 4, 5, 6});
    // With this bound, draws below 2^31 - 1 must be thrown away.
    const bound = 0x80000001;
    final raw = Xoshiro128.fromSeed('reject');
    final bounded = Xoshiro128.fromSeed('reject');
    for (var i = 0; i < 100; i++) {
      var value = raw.nextUint32();
      while (value < 0x7fffffff) {
        value = raw.nextUint32();
      }
      expect(bounded.nextInt(bound), value % bound);
    }
    expect(() => random.nextInt(0), throwsRangeError);
  });
}
