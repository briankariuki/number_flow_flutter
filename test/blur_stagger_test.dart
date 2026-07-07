// Verifies velocity readout (drives blur) and left-to-right stagger delay.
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
  testWidgets('wheel reports non-zero velocity while rolling, zero when settled', (tester) async {
    await tester.pumpWidget(const SizedBox());
    const t = TimingConfig(duration: Duration(milliseconds: 400), curve: NumberFlowCurve());
    final wheel = DigitWheel(vsync: _V(), initialDigit: 0, digitCount: 10, spin: t);

    wheel.rollTo(7, 1, t);
    var sawVelocity = false;
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 30));
      if (wheel.velocity > 0.5) sawVelocity = true;
    }
    expect(sawVelocity, isTrue, reason: 'velocity should be non-zero mid-roll (drives blur)');

    await tester.pump(const Duration(milliseconds: 400));
    expect(wheel.velocity, 0, reason: 'velocity is zero once settled');
    wheel.dispose();
  });

  testWidgets('startDelay holds the digit then rolls', (tester) async {
    await tester.pumpWidget(const SizedBox());
    const t = TimingConfig(duration: Duration(milliseconds: 300), curve: NumberFlowCurve());
    final wheel = DigitWheel(vsync: _V(), initialDigit: 0, digitCount: 10, spin: t);

    final before = wheel.scrollC;
    wheel.rollTo(5, 0, t, startDelay: const Duration(milliseconds: 100));

    // During the delay window the wheel is "animating" (pending) but hasn't
    // started decaying yet.
    await tester.pump(const Duration(milliseconds: 40));
    expect(wheel.isAnimating, isTrue);
    final duringDelay = wheel.scrollC;
    expect(duringDelay, closeTo(before, 0.001), reason: 'held at start during delay');

    // After the delay + duration it settles on target.
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pump(const Duration(milliseconds: 400));
    expect(wheel.scrollC, closeTo(5, 0.05));
    wheel.dispose();
  });
}
