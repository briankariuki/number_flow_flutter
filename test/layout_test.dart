// Tests for glyph layout math used to position digits and symbols.
import 'package:flutter_test/flutter_test.dart';
import 'package:number_flow_flutter/number_flow_flutter.dart';

const metrics = GlyphMetrics(
  charWidths: {
    '0': 12, '1': 12, '2': 12, '3': 12, '4': 12, //
    '5': 12, '6': 12, '7': 12, '8': 12, '9': 12,
    ':': 6, '.': 6, ',': 6, ' ': 8,
    r'$': 10, '%': 10, '-': 8, 'A': 10, 'M': 12, 'P': 10,
  },
  maxDigitWidth: 12,
  lineHeight: 20,
  ascent: 16,
  descent: 4,
  charBounds: {},
);

KeyedPart digit(String key, int value) => KeyedPart.digit(key, value);
KeyedPart symbol(String key, String char) => KeyedPart.symbol(key, char);

void main() {
  group('computeKeyedLayout', () {
    test('left alignment: first char starts at x=0', () {
      final parts = [digit('integer:1', 4), digit('integer:0', 2)];
      final layout = computeKeyedLayout(parts, metrics, 200, ResolvedTextAlign.left);
      expect(layout[0].x, 0);
      expect(layout[1].x, 12);
    });

    test('right alignment: last char ends at totalWidth', () {
      final parts = [digit('integer:1', 4), digit('integer:0', 2)];
      final layout = computeKeyedLayout(parts, metrics, 200, ResolvedTextAlign.right);
      final last = layout.last;
      expect(last.x + last.width, 200);
    });

    test('center alignment: content is centered', () {
      final parts = [digit('integer:1', 4), digit('integer:0', 2)];
      const contentWidth = 24.0;
      final layout = computeKeyedLayout(parts, metrics, 200, ResolvedTextAlign.center);
      expect(layout[0].x, (200 - contentWidth) / 2);
    });

    test('preserves keyed part metadata', () {
      final parts = [symbol('prefix:0', r'$'), digit('integer:0', 5)];
      final layout = computeKeyedLayout(parts, metrics, 100, ResolvedTextAlign.left);
      expect(layout[0].key, 'prefix:0');
      expect(layout[0].isDigit, isFalse);
      expect(layout[1].key, 'integer:0');
      expect(layout[1].isDigit, isTrue);
      expect(layout[1].digitValue, 5);
    });

    test('uses charWidths from metrics', () {
      final parts = [symbol('prefix:0', r'$'), digit('integer:0', 1)];
      final layout = computeKeyedLayout(parts, metrics, 100, ResolvedTextAlign.left);
      expect(layout[0].width, 10);
      expect(layout[1].width, 12);
    });

    test('superscript flag set for exponent keys', () {
      final parts = [
        digit('integer:0', 1),
        symbol('exponentSeparator:0', '×'),
        digit('exponentInteger:0', 3),
        symbol('exponentSign:0', '-'),
      ];
      final layout = computeKeyedLayout(parts, metrics, 200, ResolvedTextAlign.left);
      expect(layout[0].superscript, isFalse);
      expect(layout[1].superscript, isFalse);
      expect(layout[2].superscript, isTrue);
      expect(layout[3].superscript, isTrue);
    });

    test('superscript widths are scaled by kSuperscriptScale', () {
      final parts = [digit('integer:0', 1), digit('exponentInteger:0', 3)];
      final layout = computeKeyedLayout(parts, metrics, 200, ResolvedTextAlign.left);
      expect(layout[0].width, 12);
      expect(layout[1].width, closeTo(12 * 0.6, 1e-9));
    });
  });
}
