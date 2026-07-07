// Velocity hand-off: a roll that interrupts a spring already moving fast should
// start with non-zero velocity (momentum carried), not from rest.
import 'package:flutter/widgets.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: implementation_imports
import 'package:number_flow_flutter/src/rendering/digit_wheel.dart';
import 'package:number_flow_flutter/number_flow_flutter.dart';

class _V extends TickerProvider {
  @override
  Ticker createTicker(TickerCallback o) => Ticker(o);
}

void main() {
  testWidgets('interrupt mid-flight carries momentum (velocity stays non-zero)', (tester) async {
    await tester.pumpWidget(const SizedBox());
    const t = TimingConfig(duration: Duration(milliseconds: 500), curve: NumberFlowCurve());
    final wheel = DigitWheel(vsync: _V(), initialDigit: 0, digitCount: 10, spin: t);

    // Big roll to build real speed.
    wheel.rollTo(9, 1, t, spring: NumberFlowSpring.bouncy);
    // Let it get up to speed.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final vBefore = wheel.velocity;
    expect(vBefore, greaterThan(1.0), reason: 'spring should be moving before interrupt');

    // Interrupt with a new target.
    wheel.rollTo(3, 1, t, spring: NumberFlowSpring.bouncy);
    await tester.pump(const Duration(milliseconds: 16));
    // Momentum carried: still moving right after the interrupt.
    expect(wheel.velocity, greaterThan(1.0), reason: 'velocity should carry across the interrupt, not reset to 0');

    for (var i = 0; i < 160; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(seconds: 1));
    expect(wheel.scrollC, closeTo(3, 0.1));
    wheel.dispose();
  });
}
