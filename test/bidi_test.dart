// Tests for bidirectional (RTL) reordering of keyed parts, using hand-built
// inputs to exercise the pure reordering functions.
import 'package:flutter_test/flutter_test.dart';
import 'package:number_flow_flutter/number_flow_flutter.dart';

void main() {
  group('detectContentDirection', () {
    test('LRM at start returns ltr', () {
      expect(detectContentDirection(['‎', '1', '2']), 'ltr');
    });
    test('RLM at start returns rtl', () {
      expect(detectContentDirection(['‏', '1', '2']), 'rtl');
    });
    test('ALM returns rtl', () {
      expect(detectContentDirection(['؜', '١']), 'rtl');
    });
    test('Latin digit (no marks) returns ltr via first strong char', () {
      expect(detectContentDirection([r'$', '1', '2']), 'ltr');
    });
    test('Arabic letter (no marks) returns rtl', () {
      expect(detectContentDirection(['ا']), 'rtl');
    });
    test('Hebrew letter returns rtl', () {
      expect(detectContentDirection(['א']), 'rtl');
    });
    test('empty array returns ltr', () {
      expect(detectContentDirection([]), 'ltr');
    });
    test('only neutral characters returns ltr', () {
      expect(detectContentDirection(['.', ',', ' ']), 'ltr');
    });
  });

  group('computeVisualOrder', () {
    test('LTR base direction returns identity order', () {
      expect(computeVisualOrder(['a', 'b', 'c'], 'ltr'), [0, 1, 2]);
    });
    test('empty array returns empty', () {
      expect(computeVisualOrder([], 'rtl'), <int>[]);
      expect(computeVisualOrder([], 'ltr'), <int>[]);
    });
    test('pure RTL characters are reversed', () {
      final order = computeVisualOrder(['א', 'ב', 'ג'], 'rtl');
      expect(order, [2, 1, 0]);
    });
    test('European numbers remain LTR within RTL context', () {
      final order = computeVisualOrder(['א', '1', '2', 'ב'], 'rtl');
      final digitOrder = order.where((i) => i == 1 || i == 2).toList();
      expect(digitOrder, [1, 2]);
    });
    test('currency symbol (ET) adjacent to EN becomes EN (W5)', () {
      final order = computeVisualOrder(['א', r'$', '1', '2', 'ב'], 'rtl');
      final dollarIdx = order.indexOf(1);
      final oneIdx = order.indexOf(2);
      final twoIdx = order.indexOf(3);
      expect(dollarIdx < oneIdx, isTrue);
      expect(oneIdx < twoIdx, isTrue);
    });
    test('single character returns [0] for both directions', () {
      expect(computeVisualOrder(['a'], 'ltr'), [0]);
      expect(computeVisualOrder(['א'], 'rtl'), [0]);
    });
  });

  group('reorderKeyedParts (pure inputs)', () {
    test('LTR direction returns parts unchanged (same reference)', () {
      final parts = [KeyedPart.digit('integer:0', 5)];
      final result = reorderKeyedParts(parts, ['5'], 'ltr');
      expect(identical(result, parts), isTrue);
    });

    test('LTR content in RTL mode: no reorder (LRM detected)', () {
      final parts = [KeyedPart.digit('integer:0', 5)];
      // Raw starts with LRM → content is LTR → returned unchanged.
      final result = reorderKeyedParts(parts, ['‎', '5'], 'rtl');
      expect(identical(result, parts), isTrue);
    });

    test('empty parts returns empty array', () {
      expect(reorderKeyedParts([], [], 'rtl'), <KeyedPart>[]);
    });

    test('RTL content reorders and preserves keys', () {
      // Hebrew letter + two digits, RLM-marked as RTL content.
      final parts = [
        KeyedPart.symbol('currency:0', 'א'),
        KeyedPart.digit('integer:1', 1),
        KeyedPart.digit('integer:0', 2),
      ];
      final raw = ['‏', 'א', '1', '2'];
      final result = reorderKeyedParts(parts, raw, 'rtl');

      // Keys preserved (no dupes, same set).
      final before = parts.map((p) => p.key).toSet();
      final after = result.map((p) => p.key).toSet();
      expect(after, before);
      expect(result.length, parts.length);

      // Digits keep logical order relative to each other.
      final digitKeys = result.where((p) => p.isDigit).map((p) => p.key).toList();
      expect(digitKeys, ['integer:1', 'integer:0']);
    });
  });
}
