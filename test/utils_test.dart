// Unit tests for the pure digit-animation math (roll offset, direction).
import 'package:flutter_test/flutter_test.dart';
import 'package:number_flow_flutter/number_flow_flutter.dart';

void main() {
  group('signedDigitOffset', () {
    test('centered digit returns 0', () {
      expect(signedDigitOffset(5, 5), 0);
    });

    test('positive offset within half', () {
      expect(signedDigitOffset(7, 5), 2);
    });

    test('negative offset within half', () {
      expect(signedDigitOffset(3, 5), -2);
    });

    test('wraps around for large positive gap', () {
      expect(signedDigitOffset(1, 8), 3);
    });

    test('wraps around for large negative gap', () {
      expect(signedDigitOffset(8, 1), -3);
    });

    test('boundary: exactly at half returns negative', () {
      expect(signedDigitOffset(0, 5), -5);
    });

    group('custom digitCount', () {
      test('6-digit wheel (s10/m10)', () {
        expect(signedDigitOffset(5, 3, 6), 2);
        expect(signedDigitOffset(1, 4, 6), -3);
      });

      test('3-digit wheel (h10)', () {
        expect(signedDigitOffset(2, 0, 3), -1);
        expect(signedDigitOffset(0, 2, 3), 1);
      });
    });
  });

  group('computeRollDelta', () {
    test('same value always returns 0', () {
      expect(computeRollDelta(5, 5, 1), 0);
      expect(computeRollDelta(5, 5, -1), 0);
      expect(computeRollDelta(5, 5, 0), 0);
    });

    group('trend > 0 (always up)', () {
      test('next > prev: direct positive delta', () {
        expect(computeRollDelta(2, 8, 1), 6);
      });
      test('next < prev: wraps around upward', () {
        expect(computeRollDelta(8, 2, 1), 4);
      });
      test('adjacent: 9->0 wraps up by 1', () {
        expect(computeRollDelta(9, 0, 1), 1);
      });
    });

    group('trend < 0 (always down)', () {
      test('next < prev: direct negative delta', () {
        expect(computeRollDelta(8, 2, -1), -6);
      });
      test('next > prev: wraps around downward', () {
        expect(computeRollDelta(2, 8, -1), -4);
      });
      test('adjacent: 0->9 wraps down by -1', () {
        expect(computeRollDelta(0, 9, -1), -1);
      });
    });

    group('trend = 0 (shortest path)', () {
      test('close values take direct path', () {
        expect(computeRollDelta(4, 6, 0), 2);
        expect(computeRollDelta(6, 4, 0), -2);
      });
      test('1->9 wraps backward', () {
        expect(computeRollDelta(1, 9, 0), -2);
      });
      test('9->1 wraps forward', () {
        expect(computeRollDelta(9, 1, 0), 2);
      });
    });

    group('custom digitCount', () {
      test('6-digit wheel: 0->5 shortest wraps backward', () {
        expect(computeRollDelta(0, 5, 0, 6), -1);
      });
      test('6-digit wheel: 5->0 up wraps by 1', () {
        expect(computeRollDelta(5, 0, 1, 6), 1);
      });
      test('3-digit wheel: 0->2 down wraps by -1', () {
        expect(computeRollDelta(0, 2, -1, 3), -1);
      });
    });
  });

  group('resolveTrend', () {
    test('static value passes through regardless of values', () {
      expect(resolveTrend(staticTrend: 1, prevValue: 10, nextValue: 5), 1);
      expect(resolveTrend(staticTrend: -1, prevValue: 5, nextValue: 10), -1);
      expect(resolveTrend(staticTrend: 0, prevValue: 5, nextValue: 10), 0);
    });

    test('function is called with prev and next', () {
      Trend fn(num prev, num next) => next > prev ? 1 : -1;
      expect(resolveTrend(trendFn: fn, prevValue: 10, nextValue: 20), 1);
      expect(resolveTrend(trendFn: fn, prevValue: 20, nextValue: 10), -1);
    });

    test('function returns 0 when values are the same', () {
      Trend fn(num prev, num next) => 1;
      expect(resolveTrend(trendFn: fn, prevValue: 5, nextValue: 5), 0);
    });

    test('function returns 0 when prev is undefined (first render)', () {
      Trend fn(num prev, num next) => 1;
      expect(resolveTrend(trendFn: fn, prevValue: null, nextValue: 5), 0);
    });

    test('undefined auto-detects from direction of change', () {
      expect(resolveTrend(prevValue: 5, nextValue: 10), 1);
      expect(resolveTrend(prevValue: 10, nextValue: 5), -1);
      expect(resolveTrend(prevValue: 5, nextValue: 5), 0);
      expect(resolveTrend(prevValue: null, nextValue: 5), 0);
    });
  });

  group('parseDigitPosition', () {
    test('integer keys return position', () {
      expect(parseDigitPosition('integer:0'), 0);
      expect(parseDigitPosition('integer:1'), 1);
      expect(parseDigitPosition('integer:5'), 5);
    });

    test('fraction keys return negative positions', () {
      expect(parseDigitPosition('fraction:0'), -1);
      expect(parseDigitPosition('fraction:1'), -2);
      expect(parseDigitPosition('fraction:3'), -4);
    });

    test('time digit keys map to significance order', () {
      expect(parseDigitPosition('s1'), 0);
      expect(parseDigitPosition('s10'), 1);
      expect(parseDigitPosition('m1'), 2);
      expect(parseDigitPosition('m10'), 3);
      expect(parseDigitPosition('h1'), 4);
      expect(parseDigitPosition('h10'), 5);
    });

    test('non-digit keys return null', () {
      expect(parseDigitPosition('decimal'), isNull);
      expect(parseDigitPosition('group'), isNull);
      expect(parseDigitPosition('sep'), isNull);
      expect(parseDigitPosition('ampm:AM:0'), isNull);
    });

    test('exponent digit keys return null', () {
      expect(parseDigitPosition('exponentInteger:0'), isNull);
      expect(parseDigitPosition('exponentInteger:1'), isNull);
    });
  });

  group('getDigitCount', () {
    test('no digits prop returns 10', () {
      expect(getDigitCount(null, 'integer:0'), 10);
    });
    test('unconstrained position returns 10', () {
      expect(getDigitCount(const {1: DigitConstraint(max: 5)}, 'integer:0'), 10);
    });
    test('constrained position returns max+1', () {
      expect(getDigitCount(const {1: DigitConstraint(max: 5)}, 'integer:1'), 6);
      expect(getDigitCount(const {0: DigitConstraint(max: 3)}, 'integer:0'), 4);
    });
    test('fraction positions are never constrained', () {
      expect(getDigitCount(const {0: DigitConstraint(max: 5)}, 'fraction:0'), 10);
    });
    test('non-digit keys return 10', () {
      expect(getDigitCount(const {0: DigitConstraint(max: 5)}, 'decimal'), 10);
    });
  });

  group('isDigitChar', () {
    test('recognizes 0-9', () {
      for (var i = 0; i <= 9; i++) {
        expect(isDigitChar('$i'), isTrue);
      }
    });
    test('rejects non-digits', () {
      expect(isDigitChar('.'), isFalse);
      expect(isDigitChar(','), isFalse);
      expect(isDigitChar('-'), isFalse);
      expect(isDigitChar('a'), isFalse);
      expect(isDigitChar(' '), isFalse);
    });
    test('recognizes Arabic-Indic digits with custom zeroCodePoint', () {
      const arabZero = 0x0660;
      for (var i = 0; i <= 9; i++) {
        expect(isDigitChar(String.fromCharCode(arabZero + i), arabZero), isTrue);
      }
    });
    test('Latin digits rejected when using Arabic zeroCodePoint', () {
      expect(isDigitChar('0', 0x0660), isFalse);
      expect(isDigitChar('9', 0x0660), isFalse);
    });
  });
}
