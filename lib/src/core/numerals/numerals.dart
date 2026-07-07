/// Barrel for the numerals module.
library;

export 'detection.dart' show detectNumberingSystem, detectOutputZeroCodePoint;
export 'digits.dart'
    show
        countDigits,
        getDigitStrings,
        getZeroCodePoint,
        isDigitChar,
        isLocaleDigit,
        localeDigitValue;
