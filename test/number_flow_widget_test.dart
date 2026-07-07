// Widget-level smoke tests for NumberFlow: it builds, sizes to content,
// exposes an a11y label, animates on value change, and snaps when animations
// are disabled.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:number_flow_flutter/number_flow_flutter.dart';
import 'package:number_flow_flutter/src/widgets/flow_render.dart';

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(
    body: Center(child: Directionality(textDirection: TextDirection.ltr, child: child)),
  ),
);

void main() {
  testWidgets('renders and has non-zero size', (tester) async {
    await tester.pumpWidget(
      _host(const NumberFlow(value: 1234.5, locale: 'en_US', style: TextStyle(fontSize: 32))),
    );
    await tester.pump();
    final size = tester.getSize(find.byType(NumberFlow));
    expect(size.width, greaterThan(0));
    expect(size.height, greaterThan(0));
  });

  testWidgets('exposes a formatted accessibility label', (tester) async {
    await tester.pumpWidget(
      _host(
        const NumberFlow(
          value: 42.99,
          format: NumberFlowFormat.currency(currencyCode: 'USD', symbol: r'$'),
          locale: 'en_US',
        ),
      ),
    );
    await tester.pump();
    expect(find.bySemanticsLabel(r'$42.99'), findsOneWidget);
  });

  testWidgets('animates on value change (frames pump without error)', (tester) async {
    num value = 100;
    late StateSetter setOuter;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) {
            setOuter = setState;
            return NumberFlow(value: value, locale: 'en_US', style: const TextStyle(fontSize: 32));
          },
        ),
      ),
    );
    await tester.pump();

    setOuter(() => value = 200);
    await tester.pump(); // start animation
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    // Label reflects the new value once settled.
    expect(find.bySemanticsLabel('200'), findsOneWidget);
  });

  testWidgets('respects animated: false (no pending timers)', (tester) async {
    num value = 1;
    late StateSetter setOuter;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) {
            setOuter = setState;
            return NumberFlow(value: value, animated: false, locale: 'en_US');
          },
        ),
      ),
    );
    await tester.pump();
    setOuter(() => value = 9);
    await tester.pump();
    // No animation controllers running → settle is immediate.
    expect(find.bySemanticsLabel('9'), findsOneWidget);
  });

  group('iOS preset motion-blur defaults', () {
    FlowRenderMixin stateOf(WidgetTester tester) =>
        tester.state(find.byType(NumberFlow)) as FlowRenderMixin;

    testWidgets('iOS spring enables a prominent, early-ramping blur by default',
        (tester) async {
      await tester.pumpWidget(
        _host(const NumberFlow(value: 5, spring: NumberFlowSpring.ios, style: TextStyle(fontSize: 32))),
      );
      await tester.pump();
      final i = stateOf(tester).debugInputs!;
      // Stronger peak sigma and a lower velocity scale (blur ramps in early in
      // the roll, not only at peak speed).
      expect(i.motionBlur, 4.0);
      expect(i.motionBlurVelocityScale, 4.0);
      // The iOS preset also squishes rolling digits horizontally.
      expect(i.digitSquish, 0.3);
    });

    testWidgets('curve mode leaves blur off and uses the default velocity scale',
        (tester) async {
      await tester.pumpWidget(
        _host(const NumberFlow(value: 5, style: TextStyle(fontSize: 32))),
      );
      await tester.pump();
      final i = stateOf(tester).debugInputs!;
      expect(i.motionBlur, 0.0);
      expect(i.motionBlurVelocityScale, 8.0);
      expect(i.digitSquish, 0.0);
    });

    testWidgets('explicit values override the iOS preset', (tester) async {
      await tester.pumpWidget(
        _host(const NumberFlow(
          value: 5,
          spring: NumberFlowSpring.ios,
          motionBlur: 1.0,
          motionBlurVelocityScale: 12.0,
          digitSquish: 0.0,
          style: TextStyle(fontSize: 32),
        )),
      );
      await tester.pump();
      final i = stateOf(tester).debugInputs!;
      expect(i.motionBlur, 1.0);
      expect(i.motionBlurVelocityScale, 12.0);
      expect(i.digitSquish, 0.0);
    });
  });
}
