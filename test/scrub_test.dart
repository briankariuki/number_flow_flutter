// Simulates rapid scrubbing: many value changes mid-flight. The wheel must
// stay stable and end on the final target (no NaN/stuck/wrong-digit).
import 'package:flutter/widgets.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: implementation_imports
import 'package:number_flow_flutter/src/rendering/digit_wheel.dart';
import 'package:number_flow_flutter/number_flow_flutter.dart';

class _V extends TickerProvider {
  @override
  Ticker createTicker(TickerCallback onTick) => Ticker(onTick);
}

void main() {
  testWidgets('rapid re-targets settle on the final value (curve)', (tester) async {
    await tester.pumpWidget(const SizedBox());
    const t = TimingConfig(duration: Duration(milliseconds: 500), curve: NumberFlowCurve());
    final wheel = DigitWheel(vsync: _V(), initialDigit: 0, digitCount: 10, spin: t);

    // Fire a burst of re-targets a few ms apart, mid-flight (like a scrub).
    final targets = [3, 7, 1, 9, 4, 8, 2, 6];
    for (final d in targets) {
      wheel.rollTo(d, 0, t);
      await tester.pump(const Duration(milliseconds: 12));
      expect(wheel.scrollC.isFinite, isTrue, reason: 'scrollC must stay finite mid-scrub');
    }
    // Let the final roll settle.
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(wheel.scrollC, closeTo(targets.last.toDouble(), 0.05),
        reason: 'wheel lands on the last scrub target');
    wheel.dispose();
  });

  testWidgets('rapid re-targets settle on the final value (spring)', (tester) async {
    await tester.pumpWidget(const SizedBox());
    const t = TimingConfig(duration: Duration(milliseconds: 500), curve: NumberFlowCurve());
    final wheel = DigitWheel(vsync: _V(), initialDigit: 0, digitCount: 10, spin: t);

    final targets = [5, 2, 8, 1, 9, 3];
    for (final d in targets) {
      wheel.rollTo(d, 0, t, spring: NumberFlowSpring.ios);
      await tester.pump(const Duration(milliseconds: 12));
      expect(wheel.scrollC.isFinite, isTrue);
    }
    for (var i = 0; i < 120; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(seconds: 1));
    expect(wheel.scrollC, closeTo(targets.last.toDouble(), 0.1));
    wheel.dispose();
  });
}
