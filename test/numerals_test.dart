// Tests for numbering-system detection. detectNumberingSystem here is the
// pure, locale-driven variant.
import 'package:flutter_test/flutter_test.dart';
import 'package:number_flow_flutter/number_flow_flutter.dart';

void main() {
  group('detectNumberingSystem', () {
    test('English uses latn', () {
      expect(detectNumberingSystem('en-US'), 'latn');
    });
    test('Arabic (Egypt) uses arab', () {
      expect(detectNumberingSystem('ar-EG'), 'arab');
    });
    test('Persian uses arabext', () {
      expect(detectNumberingSystem('fa-IR'), 'arabext');
    });
    test('Bengali uses beng', () {
      expect(detectNumberingSystem('bn-BD'), 'beng');
    });
    test('Nepali uses deva', () {
      expect(detectNumberingSystem('ne-NP'), 'deva');
    });
    test('forcing -u-nu-latn overrides to Latin', () {
      expect(detectNumberingSystem('ar-EG-u-nu-latn'), 'latn');
    });
    test('-u-nu-thai requests Thai digits', () {
      expect(detectNumberingSystem('th-TH-u-nu-thai'), 'thai');
    });
    test('-u-nu-hanidec requests CJK ideographic digits', () {
      expect(detectNumberingSystem('zh-CN-u-nu-hanidec'), 'hanidec');
    });
    test('caches repeat calls', () {
      final a = detectNumberingSystem('en-US');
      final b = detectNumberingSystem('en-US');
      expect(a, b);
    });
  });

  group('getZeroCodePoint', () {
    test('latn -> 0x0030', () => expect(getZeroCodePoint('latn'), 0x0030));
    test('arab -> 0x0660', () => expect(getZeroCodePoint('arab'), 0x0660));
    test('arabext -> 0x06F0', () => expect(getZeroCodePoint('arabext'), 0x06f0));
    test('beng -> 0x09E6', () => expect(getZeroCodePoint('beng'), 0x09e6));
    test('deva -> 0x0966', () => expect(getZeroCodePoint('deva'), 0x0966));
    test('mymr -> 0x1040', () => expect(getZeroCodePoint('mymr'), 0x1040));
    test('hanidec -> 0x3007 sentinel', () => expect(getZeroCodePoint('hanidec'), 0x3007));
    test('unknown falls back to Latin', () => expect(getZeroCodePoint('nonexistent'), 0x0030));
  });

  group('getDigitStrings', () {
    test('latn returns ASCII digits', () {
      expect(getDigitStrings('latn'), ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9']);
    });
    test('arab returns Arabic-Indic digits', () {
      final d = getDigitStrings('arab');
      expect(d.length, 10);
      expect(d[0], '٠');
      expect(d[9], '٩');
    });
    test('deva returns Devanagari digits', () {
      final d = getDigitStrings('deva');
      expect(d.length, 10);
      expect(d[0], '०');
      expect(d[9], '९');
    });
    test('beng returns Bengali digits', () {
      final d = getDigitStrings('beng');
      expect(d.length, 10);
      expect(d[0], '০');
      expect(d[9], '৯');
    });
    test('hanidec returns CJK ideographic digits', () {
      final d = getDigitStrings('hanidec');
      expect(d.length, 10);
      expect(d[0], '〇');
      expect(d[1], '一');
      expect(d[5], '五');
      expect(d[9], '九');
    });
    test('caches repeat calls (same reference)', () {
      expect(identical(getDigitStrings('arab'), getDigitStrings('arab')), isTrue);
    });
    test('always returns exactly 10 elements', () {
      for (final sys in ['latn', 'arab', 'arabext', 'beng', 'deva', 'mymr', 'thai', 'hanidec']) {
        expect(getDigitStrings(sys).length, 10);
      }
    });
  });

  group('detectOutputZeroCodePoint', () {
    test('Latin string -> 0x0030', () => expect(detectOutputZeroCodePoint('1,234.56'), 0x0030));
    test('Arabic string -> 0x0660', () => expect(detectOutputZeroCodePoint('١٬٢٣٤٫٥٦'), 0x0660));
    test('Extended Arabic -> 0x06F0', () => expect(detectOutputZeroCodePoint('۱٬۲۳۴٫۵۶'), 0x06f0));
    test('Bengali -> 0x09E6', () => expect(detectOutputZeroCodePoint('১,২৩৪.৫৬'), 0x09e6));
    test('Devanagari -> 0x0966', () => expect(detectOutputZeroCodePoint('१,२३४.५६'), 0x0966));
    test('Myanmar -> 0x1040', () => expect(detectOutputZeroCodePoint('၁,၂၃၄.၅၆'), 0x1040));
    test('no digits -> Latin', () => expect(detectOutputZeroCodePoint(r'$,.'), 0x0030));
    test('empty -> Latin', () => expect(detectOutputZeroCodePoint(''), 0x0030));
    test('mixed Latin + non-digit -> Latin', () {
      expect(detectOutputZeroCodePoint(r'$1,234.56'), 0x0030);
    });
    test('hanidec string -> 0x3007', () => expect(detectOutputZeroCodePoint('一,二三四.五六'), 0x3007));
    test('single hanidec digit', () => expect(detectOutputZeroCodePoint('〇'), 0x3007));
  });

  group('localeDigitValue', () {
    test("Latin digits: '0' -> 0, '9' -> 9", () {
      expect(localeDigitValue(0x0030, 0x0030), 0);
      expect(localeDigitValue(0x0039, 0x0030), 9);
    });
    test('Arabic digits', () {
      expect(localeDigitValue(0x0660, 0x0660), 0);
      expect(localeDigitValue(0x0669, 0x0660), 9);
      expect(localeDigitValue(0x0665, 0x0660), 5);
    });
    test('hanidec digits', () {
      expect(localeDigitValue(0x3007, 0x3007), 0);
      expect(localeDigitValue(0x4e00, 0x3007), 1);
      expect(localeDigitValue(0x4e94, 0x3007), 5);
      expect(localeDigitValue(0x4e5d, 0x3007), 9);
    });
    test('non-digit returns -1', () {
      expect(localeDigitValue(65, 48), -1);
      expect(localeDigitValue(48, 0x0660), -1);
    });
    test('hanidec non-digit returns -1', () {
      expect(localeDigitValue(0x5000, 0x3007), -1);
      expect(localeDigitValue(53, 0x3007), -1);
    });
    test('negative offset returns -1', () {
      expect(localeDigitValue(47, 48), -1);
    });
  });

  group('isLocaleDigit', () {
    test('Latin digits recognized', () {
      for (var i = 0; i <= 9; i++) {
        expect(isLocaleDigit(48 + i, 48), isTrue);
      }
    });
    test('Arabic-Indic digits recognized', () {
      for (var i = 0; i <= 9; i++) {
        expect(isLocaleDigit(0x0660 + i, 0x0660), isTrue);
      }
    });
    test('Latin digits NOT recognized with Arabic zero', () {
      expect(isLocaleDigit(48, 0x0660), isFalse);
    });
    test('hanidec digits recognized', () {
      expect(isLocaleDigit(0x3007, 0x3007), isTrue);
      expect(isLocaleDigit(0x4e00, 0x3007), isTrue);
      expect(isLocaleDigit(0x4e5d, 0x3007), isTrue);
    });
    test('hanidec rejects non-digit CJK', () {
      expect(isLocaleDigit(0x5000, 0x3007), isFalse);
    });
    test('chars outside 0-9 rejected', () {
      expect(isLocaleDigit(47, 48), isFalse);
      expect(isLocaleDigit(58, 48), isFalse);
    });
  });
}
