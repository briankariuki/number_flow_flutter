// Repro for rapid randomize / fast scrub across a digit-count boundary: a slot
// that is dropped and then re-added before its fade-out finishes must be
// REVIVED (keep its wheel, roll to the new value, fade opacity back up) — not
// recreated as a brand-new slot that snaps to its value at partial opacity.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:number_flow_flutter/number_flow_flutter.dart';
import 'package:number_flow_flutter/src/widgets/flow_render.dart';

const _spin = TimingConfig(duration: Duration(milliseconds: 800), curve: NumberFlowCurve());

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(
    body: Center(
      child: Directionality(textDirection: TextDirection.ltr, child: child),
    ),
  ),
);

FlowRenderMixin _state(WidgetTester tester) => tester.state(find.byType(NumberFlow)) as FlowRenderMixin;

void main() {
  testWidgets('a slot dropped then re-added mid-exit is revived and rolls (not snapped)', (tester) async {
    num value = 835; // has integer:2 (the leading 8)
    late StateSetter set;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (c, s) {
            set = s;
            return NumberFlow(value: value, locale: 'en_US', spinTiming: _spin, style: const TextStyle(fontSize: 32));
          },
        ),
      ),
    );
    await tester.pump();

    // Drop the hundreds digit — integer:2 starts exiting (fading out).
    set(() => value = 12);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(_state(tester).exitingKeys, contains('integer:2'), reason: 'integer:2 should be mid-exit');

    // Before the fade finishes, grow again so integer:2 is needed once more.
    set(() => value = 459);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    // It must no longer be exiting, and it must be ROLLING to its new value (4)
    // rather than snapped into place.
    expect(_state(tester).exitingKeys, isNot(contains('integer:2')), reason: 'revived slot must leave the exiting set');
    expect(
      _state(tester).animatingDigitKeys,
      contains('integer:2'),
      reason: 'revived slot should roll to its new value, not snap',
    );

    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('459'), findsOneWidget);
  });

  testWidgets('revived slot fades back to full opacity (no ghost/partial digit)', (tester) async {
    num value = 500;
    late StateSetter set;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (c, s) {
            set = s;
            return NumberFlow(value: value, locale: 'en_US', spinTiming: _spin, style: const TextStyle(fontSize: 32));
          },
        ),
      ),
    );
    await tester.pump();

    set(() => value = 7); // hundreds + tens exit
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    set(() => value = 642); // both come back before fully faded
    await tester.pump();

    // Settling must end at full opacity — the number is fully visible, not a
    // washed-out revived digit.
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('642'), findsOneWidget);
    expect(_state(tester).exitingKeys, isEmpty);
  });

  testWidgets('a genuinely new digit enters partly-visible (not from zero opacity)', (tester) async {
    num value = 9;
    late StateSetter set;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (c, s) {
            set = s;
            return NumberFlow(value: value, locale: 'en_US', spinTiming: _spin, style: const TextStyle(fontSize: 32));
          },
        ),
      ),
    );
    await tester.pump();

    set(() => value = 10); // integer:1 is a brand-new leading digit
    await tester.pump(); // t=0 of the enter fade
    // It should already be clearly visible (starts at ~0.35), not ~0.
    final o = _state(tester).opacityFor('integer:1');
    expect(o, isNotNull);
    expect(o!, greaterThanOrEqualTo(0.3), reason: 'entering digit should be visible immediately, not fade from 0');

    await tester.pumpAndSettle();
    expect(_state(tester).opacityFor('integer:1'), closeTo(1.0, 0.001));
    expect(find.bySemanticsLabel('10'), findsOneWidget);
  });
}
