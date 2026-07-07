// Regression guard: curve-mode digits must actually roll (not snap). Broke once
// when the controller became unbounded and forward() targeted infinity.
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
  testWidgets('curve-mode wheel rolls smoothly through intermediate frames', (tester) async {
    await tester.pumpWidget(const SizedBox());
    const t = TimingConfig(duration: Duration(milliseconds: 400), curve: NumberFlowCurve());
    final wheel = DigitWheel(vsync: _V(), initialDigit: 0, digitCount: 10, spin: t);

    wheel.rollTo(5, 0, t); // 0->5 shortest = delta -5; scrollC starts at 0 (old digit)

    final samples = <double>[];
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      samples.add(wheel.scrollC);
    }

    // Must pass through multiple distinct intermediate positions (not snap).
    final distinct = samples.toSet();
    expect(distinct.length, greaterThan(3), reason: 'expected smooth intermediate frames, got $samples');

    await tester.pump(const Duration(milliseconds: 200));
    expect(wheel.scrollC, closeTo(5, 0.01), reason: 'must settle on target');
    wheel.dispose();
  });

  testWidgets('spring-mode overshoots then settles', (tester) async {
    await tester.pumpWidget(const SizedBox());
    const t = TimingConfig(duration: Duration(milliseconds: 400), curve: NumberFlowCurve());
    final wheel = DigitWheel(vsync: _V(), initialDigit: 0, digitCount: 10, spin: t);

    wheel.rollTo(1, 1, t, spring: NumberFlowSpring.bouncy); // up by 1

    var minC = double.infinity, maxC = -double.infinity;
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      minC = wheel.scrollC < minC ? wheel.scrollC : minC;
      maxC = wheel.scrollC > maxC ? wheel.scrollC : maxC;
    }
    await tester.pump(const Duration(seconds: 1));
    expect(wheel.scrollC, closeTo(1, 0.05), reason: 'settles on target');
    // Bouncy spring should overshoot beyond the target at some point.
    expect(maxC, greaterThan(1.0), reason: 'expected overshoot past target');
    wheel.dispose();
  });
}
