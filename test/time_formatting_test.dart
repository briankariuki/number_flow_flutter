// Tests for time-string formatting into keyed parts.
import 'package:flutter_test/flutter_test.dart';
import 'package:number_flow_flutter/number_flow_flutter.dart';

List<Map<String, String>> summarize(List<KeyedPart> parts) => parts.map((p) => {'key': p.key, 'char': p.char}).toList();

String chars(List<KeyedPart> parts) => parts.map((p) => p.char).join();

void main() {
  group('to12Hour', () {
    test('midnight: 0 -> 12', () => expect(to12Hour(0), 12));
    test('1-12 stay as-is', () {
      for (var h = 1; h <= 12; h++) {
        expect(to12Hour(h), h);
      }
    });
    test('13-23 subtract 12', () {
      expect(to12Hour(13), 1);
      expect(to12Hour(18), 6);
      expect(to12Hour(23), 11);
    });
  });

  group('formatTimeToKeyedParts', () {
    test('14:30 (24h padded)', () {
      expect(summarize(formatTimeToKeyedParts(14, 30, null, true, true)), [
        {'key': 'h10', 'char': '1'},
        {'key': 'h1', 'char': '4'},
        {'key': 'sep', 'char': ':'},
        {'key': 'm10', 'char': '3'},
        {'key': 'm1', 'char': '0'},
      ]);
    });

    test('09:05 (padded single-digit hour)', () {
      expect(summarize(formatTimeToKeyedParts(9, 5, null, true, true)), [
        {'key': 'h10', 'char': '0'},
        {'key': 'h1', 'char': '9'},
        {'key': 'sep', 'char': ':'},
        {'key': 'm10', 'char': '0'},
        {'key': 'm1', 'char': '5'},
      ]);
    });

    test('9:30 (24h no pad -> no h10)', () {
      expect(summarize(formatTimeToKeyedParts(9, 30, null, true, false)), [
        {'key': 'h1', 'char': '9'},
        {'key': 'sep', 'char': ':'},
        {'key': 'm10', 'char': '3'},
        {'key': 'm1', 'char': '0'},
      ]);
    });

    test('10:00 (two-digit hour still shows h10)', () {
      expect(formatTimeToKeyedParts(10, 0, null, true, false).map((p) => p.key), [
        'h10', 'h1', 'sep', 'm10', 'm1', //
      ]);
    });

    test('HH:MM:SS keys', () {
      expect(formatTimeToKeyedParts(14, 30, 45, true, true).map((p) => p.key), [
        'h10', 'h1', 'sep', 'm10', 'm1', 'sep2', 's10', 's1', //
      ]);
    });

    test('MM:SS countdown (no hours)', () {
      expect(summarize(formatTimeToKeyedParts(null, 5, 30, true, true)), [
        {'key': 'm10', 'char': '0'},
        {'key': 'm1', 'char': '5'},
        {'key': 'sep2', 'char': ':'},
        {'key': 's10', 'char': '3'},
        {'key': 's1', 'char': '0'},
      ]);
    });

    test('centiseconds append after seconds', () {
      expect(formatTimeToKeyedParts(null, 5, 30, true, true, 88).map((p) => p.key), [
        'm10', 'm1', 'sep2', 's10', 's1', 'csep', 'c10', 'c1', //
      ]);
      final parts = formatTimeToKeyedParts(null, 5, 30, true, true, 88);
      final c = {for (final p in parts) p.key: p.char};
      expect(c['c10'], '8');
      expect(c['c1'], '8');
    });

    group('12-hour', () {
      test('14:30 -> 2:30 PM', () => expect(chars(formatTimeToKeyedParts(14, 30, null, false, false)), '2:30 PM'));
      test('0:00 -> 12:00 AM', () => expect(chars(formatTimeToKeyedParts(0, 0, null, false, false)), '12:00 AM'));
      test('12:00 -> 12:00 PM', () => expect(chars(formatTimeToKeyedParts(12, 0, null, false, false)), '12:00 PM'));
      test('23:59 -> 11:59 PM', () => expect(chars(formatTimeToKeyedParts(23, 59, null, false, false)), '11:59 PM'));

      test('AM/PM chars have value-dependent keys', () {
        final am = formatTimeToKeyedParts(
          9,
          0,
          null,
          false,
          false,
        ).where((p) => p.key.startsWith('ampm:')).map((p) => p.key);
        final pm = formatTimeToKeyedParts(
          14,
          0,
          null,
          false,
          false,
        ).where((p) => p.key.startsWith('ampm:')).map((p) => p.key);
        expect(am, ['ampm:AM:0', 'ampm:AM:1']);
        expect(pm, ['ampm:PM:0', 'ampm:PM:1']);
      });
    });

    group('digit values', () {
      test('all digit parts correct', () {
        final digits = formatTimeToKeyedParts(14, 30, 45, true, true).where((p) => p.isDigit);
        expect(
          {for (final d in digits) d.key: d.digitValue},
          {
            'h10': 1, 'h1': 4, 'm10': 3, 'm1': 0, 's10': 4, 's1': 5, //
          },
        );
      });
      test('symbols have digitValue -1', () {
        final syms = formatTimeToKeyedParts(14, 30, 45, true, true).where((p) => !p.isDigit);
        for (final s in syms) {
          expect(s.digitValue, -1);
        }
      });
    });
  });
}
