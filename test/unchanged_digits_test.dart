// Regression: when a value increments so only the low digit changes
// (e.g. 41234 -> 41235), ONLY that digit's wheel should animate. Higher,
// unchanged digits must stay put (they were spinning a full cycle before —
// the `wheel.rollTo` was called unconditionally for every existing wheel).
//
// The roll is gated on whether the digit actually changed; unchanged digits
// stay put.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:number_flow_flutter/number_flow_flutter.dart';
import 'package:number_flow_flutter/src/widgets/flow_render.dart';

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(
    body: Center(
      child: Directionality(textDirection: TextDirection.ltr, child: child),
    ),
  ),
);

Set<String> _animating(WidgetTester tester) {
  final state = tester.state(find.byType(NumberFlow)) as FlowRenderMixin;
  return state.animatingDigitKeys;
}

void main() {
  testWidgets('41234 -> 41235 only animates the ones digit', (tester) async {
    num value = 41234;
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

    setOuter(() => value = 41235);
    await tester.pump(); // start animation
    await tester.pump(const Duration(milliseconds: 16));

    // Only integer:0 (the ones place) should be rolling.
    expect(_animating(tester), {'integer:0'});

    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('41,235'), findsOneWidget);
  });

  testWidgets('41234 -> 41334 only animates the hundreds digit', (tester) async {
    num value = 41234;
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

    setOuter(() => value = 41334);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    // integer:2 = hundreds place (integer:0 ones, :1 tens, :2 hundreds).
    expect(_animating(tester), {'integer:2'});

    await tester.pumpAndSettle();
  });

  testWidgets('99 -> 100 rolls both changed digits AND rolls the new leading digit in', (tester) async {
    num value = 99;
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

    setOuter(() => value = 100);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    // Both existing digits change 9->0; the leading '1' is a NEW slot that
    // rolls in from 0 (an entering digit starts at 0), so all three animate —
    // the entering digit no longer just fades at its final value.
    expect(_animating(tester), {'integer:0', 'integer:1', 'integer:2'});

    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('100'), findsOneWidget);
  });

  testWidgets('continuous mode DOES spin unchanged lower digits', (tester) async {
    num value = 41200;
    late StateSetter setOuter;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) {
            setOuter = setState;
            return NumberFlow(
              value: value,
              locale: 'en_US',
              continuous: true,
              trend: 1,
              style: const TextStyle(fontSize: 32),
            );
          },
        ),
      ),
    );
    await tester.pump();

    setOuter(() => value = 41300); // hundreds carry; ones/tens unchanged (0->0)
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    // Hundreds changed; in continuous mode the unchanged lower digits also spin.
    expect(_animating(tester), contains('integer:2'));
    expect(_animating(tester), contains('integer:0'));
    expect(_animating(tester), contains('integer:1'));

    await tester.pumpAndSettle();
  });
}
