// Real-font golden tests for NumberFlow / TimeFlow.
//
// A bundled Roboto (loaded in flutter_test_config.dart) replaces the default
// "Ahem" box font, so these goldens lock actual glyph shapes — not just layout,
// sizing, and mask behavior. Mid-roll frames are made deterministic by driving
// a known spinTiming with tester.pump(<fraction of duration>) instead of
// wall-clock time, so mid-roll frames are deterministic.
//
// Regenerate after intentional visual changes:
//   flutter test --update-goldens test/render_smoke_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:number_flow_flutter/number_flow_flutter.dart';

const _roboto = TextStyle(
  fontFamily: 'Roboto',
  fontSize: 48,
  color: Colors.black,
  fontWeight: FontWeight.w500,
);

// A fixed spin duration so mid-roll pumps land on reproducible frames.
const _spin = TimingConfig(duration: Duration(milliseconds: 800), curve: NumberFlowCurve());

Widget _wrap(Widget child, {TextDirection direction = TextDirection.ltr}) => MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: Directionality(textDirection: direction, child: child),
        ),
      ),
    );

/// Pumps a NumberFlow, changes its value, then advances the clock by [fraction]
/// of the spin duration to capture a deterministic mid-roll frame.
Future<void> _pumpMidRoll(
  WidgetTester tester, {
  required num from,
  required num to,
  required double fraction,
  NumberFlowFormat? format,
  double motionBlur = 0.0,
  double motionBlurVelocityScale = 8.0,
  double digitSquish = 0.0,
}) async {
  num value = from;
  late StateSetter setOuter;
  await tester.pumpWidget(
    _wrap(
      StatefulBuilder(
        builder: (context, setState) {
          setOuter = setState;
          return NumberFlow(
            value: value,
            format: format,
            locale: 'en_US',
            style: _roboto,
            spinTiming: _spin,
            motionBlur: motionBlur,
            motionBlurVelocityScale: motionBlurVelocityScale,
            digitSquish: digitSquish,
          );
        },
      ),
    ),
  );
  await tester.pump();
  setOuter(() => value = to);
  await tester.pump(); // kick off the animation (t = 0)
  await tester.pump(_spin.duration * fraction);
}

void main() {
  group('settled', () {
    testWidgets('golden: masked 12,345', (tester) async {
      await tester.pumpWidget(
        _wrap(const NumberFlow(value: 12345, locale: 'en_US', style: _roboto)),
      );
      await tester.pump();
      await expectLater(
        find.byType(NumberFlow),
        matchesGoldenFile('goldens/number_flow_masked.png'),
      );
    });

    testWidgets('golden: unmasked 12,345', (tester) async {
      await tester.pumpWidget(
        _wrap(const NumberFlow(value: 12345, mask: false, locale: 'en_US', style: _roboto)),
      );
      await tester.pump();
      await expectLater(
        find.byType(NumberFlow),
        matchesGoldenFile('goldens/number_flow_unmasked.png'),
      );
    });

    testWidgets('golden: currency \$1,234.56', (tester) async {
      await tester.pumpWidget(
        _wrap(const NumberFlow(
          value: 1234.56,
          format: NumberFlowFormat.currency(currencyCode: 'USD', symbol: r'$'),
          locale: 'en_US',
          style: _roboto,
        )),
      );
      await tester.pump();
      await expectLater(
        find.byType(NumberFlow),
        matchesGoldenFile('goldens/number_flow_currency.png'),
      );
    });

    testWidgets('golden: compact 1.2M', (tester) async {
      await tester.pumpWidget(
        _wrap(const NumberFlow(
          value: 1234567,
          format: NumberFlowFormat.compact(maxFraction: 1),
          locale: 'en_US',
          style: _roboto,
        )),
      );
      await tester.pump();
      await expectLater(
        find.byType(NumberFlow),
        matchesGoldenFile('goldens/number_flow_compact.png'),
      );
    });

    testWidgets('golden: Arabic RTL currency', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const NumberFlow(
            value: 1234.5,
            format: NumberFlowFormat.currency(currencyCode: 'EGP'),
            locale: 'ar',
            style: _roboto,
          ),
          direction: TextDirection.rtl,
        ),
      );
      await tester.pump();
      await expectLater(
        find.byType(NumberFlow),
        matchesGoldenFile('goldens/number_flow_arabic_rtl.png'),
      );
    });
  });

  // One golden per scientific-notation case — each exercises a different shape of
  // the ×10ⁿ superscript (positive/negative/multi-digit exponent, single-digit
  // mantissa, negative value). Locks that the exponent renders fully, is not
  // clipped on the right, and is not faded by the edge mask.
  group('scientific notation', () {
    const cases = <String, ({num value, int maxFraction})>{
      // 12345 → 1.23×10⁴  (positive exponent, fractional mantissa)
      'sci_1_23e4': (value: 12345, maxFraction: 2),
      // 0.0012 → 1.2×10⁻³  (negative exponent → superscript minus)
      'sci_1_2e_neg3': (value: 0.0012, maxFraction: 2),
      // 6.02e23 → 6.02×10²³  (multi-digit exponent)
      'sci_6_02e23': (value: 6.02e23, maxFraction: 2),
      // 5000 → 5×10³  (single-digit mantissa, no decimal)
      'sci_5e3': (value: 5000, maxFraction: 0),
      // -5000 → -5×10³  (negative value → leading sign on the mantissa)
      'sci_neg5e3': (value: -5000, maxFraction: 0),
    };

    cases.forEach((name, c) {
      testWidgets('golden: $name', (tester) async {
        await tester.pumpWidget(
          _wrap(NumberFlow(
            value: c.value,
            format: NumberFlowFormat.scientific(maxFraction: c.maxFraction),
            locale: 'en_US',
            style: _roboto,
          )),
        );
        await tester.pump();
        await expectLater(
          find.byType(NumberFlow),
          matchesGoldenFile('goldens/$name.png'),
        );
      });
    });
  });

  // NumberFlow's linear() curve front-loads hard: at time-fraction 0.5 the eased
  // progress is already ~94%, so a mid-roll golden must sample EARLY. We use
  // small fractions where the eased position is clearly in transit
  // (~0.07 eased at f=0.05, ~0.45 eased at f=0.15) so the goldens capture real
  // partial-scroll frames, not settled numbers.
  group('mid-roll (deterministic, early sample)', () {
    testWidgets('golden: single digit 4->5 at f=0.05', (tester) async {
      await _pumpMidRoll(tester, from: 41234, to: 41235, fraction: 0.05);
      await expectLater(
        find.byType(NumberFlow),
        matchesGoldenFile('goldens/roll_single_f05.png'),
      );
    });

    testWidgets('golden: single digit 4->5 at f=0.15', (tester) async {
      await _pumpMidRoll(tester, from: 41234, to: 41235, fraction: 0.15);
      await expectLater(
        find.byType(NumberFlow),
        matchesGoldenFile('goldens/roll_single_f15.png'),
      );
    });

    testWidgets('golden: carry 99->100 at f=0.15', (tester) async {
      await _pumpMidRoll(tester, from: 99, to: 100, fraction: 0.15);
      await expectLater(
        find.byType(NumberFlow),
        matchesGoldenFile('goldens/roll_carry_f15.png'),
      );
    });

    // Heavy frosted motion blur, with a low velocity scale so the blur is near
    // full sigma mid-roll. The rolling ones digit is softly blurred (isotropic
    // frost) while it's fast, sharpening as it settles. Diff against
    // roll_single_f15.png (no blur) to see the effect.
    testWidgets('golden: heavy frosted motion blur 4->5 at f=0.15', (tester) async {
      await _pumpMidRoll(
        tester,
        from: 41234,
        to: 41235,
        fraction: 0.15,
        motionBlur: 12,
        motionBlurVelocityScale: 3,
      );
      await expectLater(
        find.byType(NumberFlow),
        matchesGoldenFile('goldens/roll_heavy_blur_f15.png'),
      );
    });

    // Horizontal digit squish: the rolling ones digit compresses toward scaleX
    // 0.7 while it's fast, springing back as it settles. Diff against
    // roll_single_f15.png (no squish) to see the compression.
    testWidgets('golden: digit squish 4->5 at f=0.15', (tester) async {
      await _pumpMidRoll(
        tester,
        from: 41234,
        to: 41235,
        fraction: 0.15,
        digitSquish: 0.3,
        motionBlurVelocityScale: 3,
      );
      await expectLater(
        find.byType(NumberFlow),
        matchesGoldenFile('goldens/roll_squish_f15.png'),
      );
    });
  });

  group('TimeFlow', () {
    testWidgets('golden: 12:59:59 settled', (tester) async {
      await tester.pumpWidget(
        _wrap(const TimeFlow(hours: 12, minutes: 59, seconds: 59, style: _roboto)),
      );
      await tester.pump();
      await expectLater(
        find.byType(TimeFlow),
        matchesGoldenFile('goldens/timeflow_settled.png'),
      );
    });

    testWidgets('golden: second wrap 59->00 at f=0.15', (tester) async {
      int seconds = 59;
      late StateSetter setOuter;
      await tester.pumpWidget(
        _wrap(
          StatefulBuilder(
            builder: (context, setState) {
              setOuter = setState;
              return TimeFlow(
                minutes: 12,
                seconds: seconds,
                style: _roboto,
                spinTiming: _spin,
              );
            },
          ),
        ),
      );
      await tester.pump();
      setOuter(() => seconds = 0);
      await tester.pump();
      await tester.pump(_spin.duration * 0.15);
      await expectLater(
        find.byType(TimeFlow),
        matchesGoldenFile('goldens/timeflow_wrap_f15.png'),
      );
    });
  });
}
