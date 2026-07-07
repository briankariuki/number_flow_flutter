// Tests for the formatted-parts builder. Asserts on part types/keys/
// digitValues, not exact separator glyphs (ICU/locale-version dependent).
import 'package:flutter_test/flutter_test.dart';
import 'package:number_flow_flutter/number_flow_flutter.dart';

void main() {
  group('formatToKeyedParts — decimal (en)', () {
    test('simple integer keys ones..N right-to-left', () {
      final r = formatToKeyedParts(42, locale: 'en_US');
      final digits = r.parts.where((p) => p.isDigit).toList();
      expect(digits.map((p) => p.key), ['integer:1', 'integer:0']);
      expect(digits.map((p) => p.digitValue), [4, 2]);
    });

    test('grouped thousands: integer digits keyed 0..6, one group symbol', () {
      final r = formatToKeyedParts(1234567, locale: 'en_US');
      final integers = r.parts.where((p) => p.key.startsWith('integer:')).toList();
      expect(integers.length, 7);
      // Parts are in visual (left-to-right) order: 1,2,3,4,5,6,7.
      expect(integers.map((p) => p.digitValue), [1, 2, 3, 4, 5, 6, 7]);
      // Keys run right-to-left: rightmost digit (7) is integer:0.
      expect(integers.last.key, 'integer:0');
      expect(integers.first.key, 'integer:6');
      final groups = r.parts.where((p) => p.key.startsWith('group:')).toList();
      expect(groups.length, 2); // 1,234,567
      expect(groups.every((p) => p.type == KeyedPartType.symbol), isTrue);
    });

    test('decimal splits integer/fraction with a decimal symbol', () {
      final r = formatToKeyedParts(
        3.14,
        format: const NumberFlowFormat.decimal(minFraction: 2, maxFraction: 2),
        locale: 'en_US',
      );
      final ints = r.parts.where((p) => p.key.startsWith('integer:')).toList();
      final fracs = r.parts.where((p) => p.key.startsWith('fraction:')).toList();
      expect(ints.map((p) => p.digitValue), [3]);
      expect(fracs.map((p) => p.key), ['fraction:0', 'fraction:1']);
      expect(fracs.map((p) => p.digitValue), [1, 4]);
      expect(r.parts.where((p) => p.key.startsWith('decimal:')).length, 1);
    });
  });

  group('formatToKeyedParts — currency & percent', () {
    test('currency has a symbol/literal prefix and correct digits', () {
      final r = formatToKeyedParts(
        1234.5,
        format: const NumberFlowFormat.currency(currencyCode: 'USD', symbol: r'$'),
        locale: 'en_US',
      );
      final ints = r.parts.where((p) => p.key.startsWith('integer:')).toList();
      expect(ints.map((p) => p.digitValue), [1, 2, 3, 4]); // visual order
      // A non-digit currency glyph is present somewhere.
      expect(r.parts.any((p) => p.type == KeyedPartType.symbol && p.char == r'$'), isTrue);
    });

    test('percent: 0.856 -> integer digits 8,6 and a percent symbol', () {
      final r = formatToKeyedParts(
        0.856,
        format: const NumberFlowFormat.percent(),
        locale: 'en_US',
      );
      final ints = r.parts.where((p) => p.key.startsWith('integer:')).toList();
      expect(ints.map((p) => p.digitValue), [8, 6]); // visual order
      expect(r.parts.any((p) => p.char == '%'), isTrue);
    });
  });

  group('formatToKeyedParts — sign display', () {
    test('negative produces a sign part', () {
      final r = formatToKeyedParts(-42, locale: 'en_US');
      expect(r.parts.any((p) => p.key.startsWith('sign:')), isTrue);
    });

    test('signDisplay.always adds a plus for positives', () {
      final r = formatToKeyedParts(
        42,
        format: const NumberFlowFormat.decimal(sign: SignDisplay.always),
        locale: 'en_US',
      );
      expect(r.parts.any((p) => p.key.startsWith('sign:') && p.char == '+'), isTrue);
    });

    test('signDisplay.never strips the minus', () {
      final r = formatToKeyedParts(
        -42,
        format: const NumberFlowFormat.decimal(sign: SignDisplay.never),
        locale: 'en_US',
      );
      expect(r.parts.any((p) => p.key.startsWith('sign:')), isFalse);
    });
  });

  group('formatToKeyedParts — prefix/suffix', () {
    test('prefix and suffix chars are keyed and present', () {
      final r = formatToKeyedParts(5, locale: 'en_US', prefix: '~', suffix: '!');
      expect(r.parts.first.key, 'prefix:0');
      expect(r.parts.first.char, '~');
      expect(r.parts.last.key, 'suffix:0');
      expect(r.parts.last.char, '!');
    });
  });

  group('formatter caching', () {
    test('same options return the identical cached instance', () {
      final a = getOrCreateFormatter(
        const NumberFlowFormat.decimal(minFraction: 2),
        'en_US',
      );
      final b = getOrCreateFormatter(
        const NumberFlowFormat.decimal(minFraction: 2),
        'en_US',
      );
      expect(identical(a, b), isTrue);
    });

    test('different options return different instances', () {
      final a = getOrCreateFormatter(
        const NumberFlowFormat.decimal(minFraction: 1),
        'en_US',
      );
      final b = getOrCreateFormatter(
        const NumberFlowFormat.decimal(minFraction: 3),
        'en_US',
      );
      expect(identical(a, b), isFalse);
    });
  });
}
