// Tests for continuous-spin part keying: how keyed parts are matched and
// carried across value changes.
import 'package:flutter_test/flutter_test.dart';
import 'package:number_flow_flutter/number_flow_flutter.dart';

KeyedPart digit(String key, int value) => KeyedPart.digit(key, value);
KeyedPart symbol(String key, String char) => KeyedPart.symbol(key, char);

/// Builds keyed parts for an integer value (integer:0 = ones, RTL keying).
List<KeyedPart> integerParts(int value) {
  final str = '$value';
  final parts = <KeyedPart>[];
  for (var i = 0; i < str.length; i++) {
    final pos = str.length - 1 - i;
    parts.add(digit('integer:$pos', int.parse(str[i])));
  }
  return parts;
}

List<KeyedPart> timeParts(int h, int m, int s) => [
  digit('h10', h ~/ 10),
  digit('h1', h % 10),
  symbol('sep', ':'),
  digit('m10', m ~/ 10),
  digit('m1', m % 10),
  symbol('sep2', ':'),
  digit('s10', s ~/ 10),
  digit('s1', s % 10),
];

void main() {
  group('computeContinuousGenerations', () {
    test('100->200: ones and tens spin, hundreds does not', () {
      final result = computeContinuousGenerations(integerParts(100), integerParts(200), {});
      expect(result.containsKey('integer:2'), isFalse);
      expect(result['integer:1'], 1);
      expect(result['integer:0'], 1);
    });

    test('100->101: only ones changed, no continuous spin', () {
      final result = computeContinuousGenerations(integerParts(100), integerParts(101), {});
      expect(result.length, 0);
    });

    test('no digit changed: returns previous generations unchanged', () {
      final parts = integerParts(100);
      final prevGen = {'integer:0': 3};
      final result = computeContinuousGenerations(parts, parts, prevGen);
      expect(identical(result, prevGen), isTrue);
    });

    test('generations accumulate across transitions', () {
      final gen1 = computeContinuousGenerations(integerParts(100), integerParts(200), {});
      expect(gen1['integer:0'], 1);
      final gen2 = computeContinuousGenerations(integerParts(200), integerParts(300), gen1);
      expect(gen2['integer:0'], 2);
      expect(gen2['integer:1'], 2);
    });

    test('entering digit (not in prev) is not affected', () {
      final result = computeContinuousGenerations(integerParts(9), integerParts(10), {});
      expect(result.containsKey('integer:1'), isFalse);
    });

    test('changed digit below max is not marked for spin', () {
      final result = computeContinuousGenerations(integerParts(120), integerParts(230), {});
      expect(result['integer:0'], 1);
      expect(result.containsKey('integer:1'), isFalse);
    });

    test('time keys: 1:00:00->2:00:00 spins m and s digits', () {
      final result = computeContinuousGenerations(timeParts(1, 0, 0), timeParts(2, 0, 0), {});
      expect(result['m10'], 1);
      expect(result['m1'], 1);
      expect(result['s10'], 1);
      expect(result['s1'], 1);
      expect(result.containsKey('h10'), isFalse);
    });

    test('symbols are ignored', () {
      final prev = [digit('integer:1', 1), symbol('group:0', ','), digit('integer:0', 0)];
      final current = [digit('integer:1', 2), symbol('group:0', ','), digit('integer:0', 0)];
      final result = computeContinuousGenerations(prev, current, {});
      expect(result['integer:0'], 1);
      expect(result.containsKey('group:0'), isFalse);
    });
  });
}
