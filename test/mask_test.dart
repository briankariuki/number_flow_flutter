// Tests for the edge-fade mask geometry.
import 'package:flutter_test/flutter_test.dart';
import 'package:number_flow_flutter/number_flow_flutter.dart';

const baseMetrics = GlyphMetrics(
  charWidths: {'0': 10, '1': 10, '5': 10, 'y': 10, 'g': 10},
  maxDigitWidth: 10,
  lineHeight: 24,
  ascent: -18,
  descent: 6,
  charBounds: {
    '0': CharBounds(top: -14, bottom: 0),
    '1': CharBounds(top: -14, bottom: 0),
    '5': CharBounds(top: -14, bottom: 0),
    'y': CharBounds(top: -12, bottom: 5),
    'g': CharBounds(top: -12, bottom: 5),
  },
);

CharLayout makeEntry(String char, {bool superscript = false, String? key}) {
  final isDigit = char.codeUnitAt(0) >= 0x30 && char.codeUnitAt(0) <= 0x39;
  return CharLayout(
    key: key ?? 'test:$char',
    char: char,
    isDigit: isDigit,
    digitValue: isDigit ? int.parse(char) : -1,
    x: 0,
    width: 10,
    superscript: superscript,
  );
}

void main() {
  group('computeAdaptiveMaskHeights', () {
    test('digits only: large bottom dead zone (no descenders)', () {
      final layout = [makeEntry('1'), makeEntry('5')];
      final result = computeAdaptiveMaskHeights(layout, {}, baseMetrics);
      expect(result.top, greaterThan(0));
      expect(result.bottom, greaterThan(0));
      expect(result.expansionBottom, lessThanOrEqualTo(result.expansionTop));
    });

    test('characters with descenders: smaller bottom dead zone', () {
      final digitsOnly = [makeEntry('1')];
      final withDescenders = [makeEntry('y'), makeEntry('g')];
      final digitsResult = computeAdaptiveMaskHeights(digitsOnly, {}, baseMetrics);
      final descResult = computeAdaptiveMaskHeights(withDescenders, {}, baseMetrics);
      expect(descResult.expansionBottom, greaterThan(digitsResult.expansionBottom));
    });

    test('empty layout: top dead zone large enough, bottom may expand', () {
      final result = computeAdaptiveMaskHeights([], {}, baseMetrics);
      expect(result.expansionTop, 0);
      final targetGradient = 0.2 * baseMetrics.lineHeight;
      final deadZoneBottom = baseMetrics.descent - 0 - 2;
      expect(result.expansionBottom, closeTo(targetGradient - deadZoneBottom, 1e-5));
    });

    test('superscript entries are skipped', () {
      final layout = [
        makeEntry('5'),
        makeEntry('1', superscript: true, key: 'exponentInteger:0'),
      ];
      final without = computeAdaptiveMaskHeights([makeEntry('5')], {}, baseMetrics);
      final withSup = computeAdaptiveMaskHeights(layout, {}, baseMetrics);
      expect(withSup.top, without.top);
      expect(withSup.bottom, without.bottom);
      expect(withSup.expansionTop, without.expansionTop);
      expect(withSup.expansionBottom, without.expansionBottom);
    });

    test('exiting entries contribute to bounds', () {
      final exiting = {'exit:y': makeEntry('y', key: 'exit:y')};
      final withExiting = computeAdaptiveMaskHeights([], exiting, baseMetrics);
      final withoutExiting = computeAdaptiveMaskHeights([], {}, baseMetrics);
      expect(
        withExiting.expansionBottom,
        greaterThanOrEqualTo(withoutExiting.expansionBottom),
      );
    });

    test('expansion fills gap when dead zone < target gradient', () {
      const tightMetrics = GlyphMetrics(
        charWidths: {'0': 10},
        maxDigitWidth: 10,
        lineHeight: 19,
        ascent: -18,
        descent: 1,
        charBounds: {'0': CharBounds(top: -14, bottom: 0.5)},
      );
      final result = computeAdaptiveMaskHeights([makeEntry('0')], {}, tightMetrics);
      expect(result.expansionBottom, greaterThan(0));
      final targetGradient = 0.2 * tightMetrics.lineHeight;
      expect(result.bottom, closeTo(targetGradient, 1e-5));
    });

    test('mixed layout + exiting: both contribute to maximum bounds', () {
      final layout = [makeEntry('0')];
      final exiting = {'exit:g': makeEntry('g', key: 'exit:g')};
      final combined = computeAdaptiveMaskHeights(layout, exiting, baseMetrics);
      final layoutOnly = computeAdaptiveMaskHeights(layout, {}, baseMetrics);
      final exitingOnly = computeAdaptiveMaskHeights([], exiting, baseMetrics);
      expect(combined.bottom, exitingOnly.bottom);
      expect(combined.top, layoutOnly.top);
    });
  });
}
