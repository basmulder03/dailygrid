/// Our own PRNG. Published puzzles depend on every bit of this file: never change
/// its output. Only 32-bit masked operations, so results match on every platform.
library;

import 'dart:convert';

const int _mask = 0xffffffff;

/// Low 32 bits of `a * b`, split in 16-bit halves so no intermediate exceeds 2^53.
int mul32(int a, int b) {
  final low = (a & 0xffff) * (b & 0xffff);
  final mid =
      (((a >>> 16) & 0xffff) * (b & 0xffff) +
          (a & 0xffff) * ((b >>> 16) & 0xffff)) &
      0xffff;
  return (low + mid * 0x10000) & _mask;
}

int _rotl(int x, int k) => ((x << k) & _mask) | (x >>> (32 - k));

/// FNV-1a, 32 bit, over the UTF-8 bytes of [text].
int fnv1a32(String text) {
  var hash = 0x811c9dc5;
  for (final byte in utf8.encode(text)) {
    hash = mul32((hash ^ byte) & _mask, 0x01000193);
  }
  return hash;
}

class SplitMix32 {
  SplitMix32(int seed) : _state = seed & _mask;

  int _state;

  int next() {
    _state = (_state + 0x9e3779b9) & _mask;
    var z = _state;
    z = mul32((z ^ (z >>> 16)) & _mask, 0x21f0aaad);
    z = mul32((z ^ (z >>> 15)) & _mask, 0x735a2d97);
    return (z ^ (z >>> 15)) & _mask;
  }
}

/// xoshiro128**.
class Xoshiro128 {
  Xoshiro128.fromState(int a, int b, int c, int d)
    : _s0 = a & _mask,
      _s1 = b & _mask,
      _s2 = c & _mask,
      _s3 = d & _mask;

  factory Xoshiro128.fromSeed(String seed) {
    final mix = SplitMix32(fnv1a32(seed));
    return Xoshiro128.fromState(mix.next(), mix.next(), mix.next(), mix.next());
  }

  int _s0, _s1, _s2, _s3;

  /// Next unsigned 32-bit value.
  int nextUint32() {
    final result = mul32(_rotl(mul32(_s1, 5), 7), 9);
    final t = (_s1 << 9) & _mask;
    _s2 ^= _s0;
    _s3 ^= _s1;
    _s1 ^= _s2;
    _s0 ^= _s3;
    _s2 ^= t;
    _s3 = _rotl(_s3, 11);
    return result;
  }

  /// Uniform value in `[0, bound)`, rejecting the draws that would bias it.
  int nextInt(int bound) {
    if (bound <= 0 || bound > 0x100000000) {
      throw RangeError.range(bound, 1, 0x100000000, 'bound');
    }
    final threshold = (0x100000000 - bound) % bound;
    while (true) {
      final value = nextUint32();
      if (value >= threshold) return value % bound;
    }
  }
}
