// Tests for compact / scientific / engineering notation.
//
// Asserts on STRUCTURE (part types, keys, digitValues) and the ×10 exponent
// rewrite — not on exact separator glyphs where they're ICU-dependent (the
// digits and the × / superscript keying are the contract).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:number_flow_flutter/number_flow_flutter.dart';

String chars(List<KeyedPart> parts) => parts.map((p) => p.char).join();
Map<String, String> keyed(List<KeyedPart> parts) => {for (final p in parts) p.key: p.char};

// Synthetic metrics for layout-level assertions (superscript flag).
const _metrics = GlyphMetrics(
  charWidths: {
    '0': 12, '1': 12, '2': 12, '3': 12, '4': 12, //
    '5': 12, '6': 12, '7': 12, '8': 12, '9': 12,
    '.': 6, ',': 6, '-': 8, '×': 12,
  },
  maxDigitWidth: 12,
  lineHeight: 20,
  ascent: 16,
  descent: 4,
  charBounds: {},
);

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(
    body: Center(
      child: Directionality(textDirection: TextDirection.ltr, child: child),
    ),
  ),
);

void main() {
  group('compact', () {
    test('1200 -> 1.2K', () {
      final r = formatToKeyedParts(1200, format: const NumberFlowFormat.compact(), locale: 'en_US');
      expect(chars(r.parts), '1.2K');
      final k = keyed(r.parts);
      expect(k['integer:0'], '1');
      expect(k['fraction:0'], '2');
      expect(k['literal:0'], 'K'); // compact suffix keyed LTR as a symbol
    });

    test('3_000_000 -> 3M, 1.5B', () {
      expect(chars(formatToKeyedParts(3000000, format: const NumberFlowFormat.compact(), locale: 'en_US').parts), '3M');
      expect(
        chars(formatToKeyedParts(1500000000, format: const NumberFlowFormat.compact(), locale: 'en_US').parts),
        '1.5B',
      );
    });

    test('below 1000 is not abbreviated, integers key RTL', () {
      final r = formatToKeyedParts(999, format: const NumberFlowFormat.compact(), locale: 'en_US');
      expect(chars(r.parts), '999');
      final k = keyed(r.parts);
      expect(k['integer:0'], '9'); // ones
      expect(k['integer:2'], '9'); // hundreds
    });

    test('a11y label matches the plain compact string', () {
      expect(formatToString(1200, const NumberFlowFormat.compact(), 'en_US'), '1.2K');
    });
  });

  group('scientific (×10 rewrite)', () {
    test('12000 -> mantissa 1.2 + ×10 + exponent 4', () {
      final r = formatToKeyedParts(12000, format: const NumberFlowFormat.scientific(maxFraction: 2), locale: 'en_US');
      final k = keyed(r.parts);
      expect(k['integer:0'], '1');
      expect(k['fraction:0'], '2');
      // The "E" separator is rewritten to a literal ×10.
      expect(k['exponentSeparator:0'], '×');
      expect(k['exponentSeparator:1'], '1');
      expect(k['exponentSeparator:2'], '0');
      expect(k['exponentInteger:0'], '4');
      // Rendered visual form.
      expect(chars(r.parts), '1.2×104');
    });

    test('negative exponent gets exponentSign', () {
      final r = formatToKeyedParts(0.0012, format: const NumberFlowFormat.scientific(maxFraction: 2), locale: 'en_US');
      final k = keyed(r.parts);
      expect(k['exponentSign:0'], '-');
      expect(k['exponentInteger:0'], '3');
    });

    test('exponent digits + sign lay out as superscript; ×10 is not', () {
      final r = formatToKeyedParts(0.0012, format: const NumberFlowFormat.scientific(maxFraction: 2), locale: 'en_US');
      final layout = computeKeyedLayout(r.parts, _metrics, 0, ResolvedTextAlign.left);
      final byKey = {for (final c in layout) c.key: c};
      expect(byKey['exponentInteger:0']!.superscript, isTrue);
      expect(byKey['exponentSign:0']!.superscript, isTrue);
      expect(byKey['exponentSeparator:0']!.superscript, isFalse); // ×
      expect(byKey['exponentSeparator:2']!.superscript, isFalse); // 0 of "10"
      expect(byKey['integer:0']!.superscript, isFalse); // mantissa
    });

    test('exponentInteger keys RTL (multi-digit exponent)', () {
      // 6.02e23 → "6.02E23"; exponent 23 keys ones=:0=3, tens=:1=2.
      final r = formatToKeyedParts(6.02e23, format: const NumberFlowFormat.scientific(maxFraction: 2), locale: 'en_US');
      final k = keyed(r.parts);
      expect(k['exponentInteger:0'], '3');
      expect(k['exponentInteger:1'], '2');
    });

    test('a11y label keeps the plain E form', () {
      expect(formatToString(12000, const NumberFlowFormat.scientific(maxFraction: 2), 'en_US'), '1.2E4');
    });
  });

  group('engineering (exponent multiple of 3)', () {
    test('12000 -> 12 ×10^3', () {
      final r = formatToKeyedParts(12000, format: const NumberFlowFormat.engineering(maxFraction: 2), locale: 'en_US');
      final k = keyed(r.parts);
      expect(k['integer:1'], '1');
      expect(k['integer:0'], '2'); // mantissa "12"
      expect(k['exponentInteger:0'], '3'); // exponent is a multiple of 3
      expect(chars(r.parts), '12×103');
    });

    test('1_500_000 -> 1.5 ×10^6', () {
      expect(formatToString(1500000, const NumberFlowFormat.engineering(maxFraction: 2), 'en_US'), '1.5E6');
    });

    test('zero -> 0E0', () {
      expect(formatToString(0, const NumberFlowFormat.engineering(), 'en_US'), '0E0');
    });

    test('negative -> leading sign, mantissa, exponent', () {
      final r = formatToKeyedParts(-12000, format: const NumberFlowFormat.engineering(maxFraction: 1), locale: 'en_US');
      final k = keyed(r.parts);
      expect(k['sign:0'], anyOf('-', '−'));
      expect(k['integer:1'], '1');
      expect(k['integer:0'], '2');
      expect(k['exponentInteger:0'], '3');
    });

    test('maxFraction trims trailing zeros; exponent stays multiple of 3', () {
      // 5e7 = 50 000 000 → mantissa 50, exp 6 (50×10^6).
      final s = formatToString(50000000, const NumberFlowFormat.engineering(maxFraction: 2), 'en_US');
      expect(s, '50E6');
    });
  });

  group('widget', () {
    testWidgets('scientific renders and has plain-form a11y label', (tester) async {
      await tester.pumpWidget(
        _host(
          const NumberFlow(
            value: 12000,
            format: NumberFlowFormat.scientific(maxFraction: 2),
            locale: 'en_US',
            style: TextStyle(fontSize: 32),
          ),
        ),
      );
      await tester.pump();
      expect(find.bySemanticsLabel('1.2E4'), findsOneWidget);
      expect(tester.getSize(find.byType(NumberFlow)).width, greaterThan(0));
    });

    testWidgets('compact animates value change and settles', (tester) async {
      num v = 1200;
      late StateSetter set;
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (c, s) {
              set = s;
              return NumberFlow(
                value: v,
                format: const NumberFlowFormat.compact(),
                locale: 'en_US',
                style: const TextStyle(fontSize: 32),
              );
            },
          ),
        ),
      );
      await tester.pump();
      expect(find.bySemanticsLabel('1.2K'), findsOneWidget);
      set(() => v = 1300);
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('1.3K'), findsOneWidget);
    });
  });
}
