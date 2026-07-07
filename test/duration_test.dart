// Guards that spinTiming.duration actually drives the curve-mode roll length.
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
  testWidgets('300ms roll finishes ~300ms; 1500ms roll still going at 350ms', (tester) async {
    await tester.pumpWidget(const SizedBox());

    final short = DigitWheel(
      vsync: _V(),
      initialDigit: 0,
      digitCount: 10,
      spin: const TimingConfig(duration: Duration(milliseconds: 300), curve: NumberFlowCurve()),
    );
    short.rollTo(5, 1, const TimingConfig(duration: Duration(milliseconds: 300), curve: NumberFlowCurve()));
    for (var i = 0; i < 22; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    } // ~350ms
    expect(short.isAnimating, isFalse, reason: '300ms roll done by 320ms');
    short.dispose();

    final long = DigitWheel(
      vsync: _V(),
      initialDigit: 0,
      digitCount: 10,
      spin: const TimingConfig(duration: Duration(milliseconds: 1500), curve: NumberFlowCurve()),
    );
    long.rollTo(5, 1, const TimingConfig(duration: Duration(milliseconds: 1500), curve: NumberFlowCurve()));
    for (var i = 0; i < 22; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    } // ~350ms
    expect(long.isAnimating, isTrue, reason: '1500ms roll still going at 350ms');
    await tester.pump(const Duration(milliseconds: 1600));
    long.dispose();
  });
}
