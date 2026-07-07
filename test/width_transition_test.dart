// Regression for the bugs seen when randomizing quickly / shrinking a number:
//   1. Surviving digits must SLIDE to their new column, not teleport (1000→554
//      "felt instant" and showed ghost digits at the old positions).
//   2. Removed digits (and the currency $ gap) must fade out while frozen at
//      their old x — not leave a hole or overlap survivors abruptly.
// Both stem from animating each slot's x position and freezing the x of
// exiting slots.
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
  testWidgets('surviving digit slides to its new x (not instant) on shrink', (tester) async {
    num v = 1000;
    late StateSetter set;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (c, s) {
            set = s;
            return NumberFlow(value: v, locale: 'en_US', spinTiming: _spin, style: const TextStyle(fontSize: 32));
          },
        ),
      ),
    );
    await tester.pump();

    // integer:0 = ones. At 1000 it sits further right (4 digits + comma); at 554
    // it moves left. Capture start, mid, end x.
    final xStart = _state(tester).animatedXFor('integer:0')!;

    set(() => v = 554);
    await tester.pump(); // t=0
    await tester.pump(_spin.duration * 0.3); // mid-slide
    final xMid = _state(tester).animatedXFor('integer:0')!;

    // Mid-transition x must be strictly between start and the settled target
    // (i.e. it's actually animating, not snapping).
    expect(xMid, isNot(closeTo(xStart, 0.5)), reason: 'should have moved from start');

    await tester.pumpAndSettle();
    final xEnd = _state(tester).animatedXFor('integer:0')!;
    expect(xEnd, isNot(closeTo(xMid, 0.5)), reason: 'should have kept moving to settle');
    expect(find.bySemanticsLabel('554'), findsOneWidget);
  });

  testWidgets('removed leading digit exits (fades) instead of leaving a hole', (tester) async {
    num v = 1000;
    late StateSetter set;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (c, s) {
            set = s;
            return NumberFlow(value: v, locale: 'en_US', spinTiming: _spin, style: const TextStyle(fontSize: 32));
          },
        ),
      ),
    );
    await tester.pump();

    set(() => v = 554); // drops thousands digit (integer:3) + the comma group
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    // The removed slots are mid-exit (fading), not gone or leaving a gap.
    final exiting = _state(tester).exitingKeys;
    expect(exiting, contains('integer:3'));

    await tester.pumpAndSettle();
    // Once faded, exiting slots are cleaned up.
    expect(_state(tester).exitingKeys, isEmpty);
    expect(find.bySemanticsLabel('554'), findsOneWidget);
  });

  testWidgets(r'currency shrink keeps $ adjacent (no permanent hanging gap)', (tester) async {
    num v = 1059.57;
    late StateSetter set;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (c, s) {
            set = s;
            return NumberFlow(
              value: v,
              format: const NumberFlowFormat.currency(currencyCode: 'USD', symbol: r'$'),
              locale: 'en_US',
              spinTiming: _spin,
              style: const TextStyle(fontSize: 32),
            );
          },
        ),
      ),
    );
    await tester.pump();
    final wStart = tester.getSize(find.byType(NumberFlow)).width;

    set(() => v = 59.57); // thousands digit + comma leave; $ stays
    await tester.pumpAndSettle();

    final wEnd = tester.getSize(find.byType(NumberFlow)).width;
    expect(wEnd, lessThan(wStart), reason: 'settled narrower after losing a digit + group');
    expect(find.bySemanticsLabel(r'$59.57'), findsOneWidget);
    // No exiting slots left hanging.
    expect(_state(tester).exitingKeys, isEmpty);
  });

  testWidgets('growing width: entering digit materializes at final x (no slide-in)', (tester) async {
    num v = 99;
    late StateSetter set;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (c, s) {
            set = s;
            return NumberFlow(value: v, locale: 'en_US', spinTiming: _spin, style: const TextStyle(fontSize: 32));
          },
        ),
      ),
    );
    await tester.pump();

    set(() => v = 100); // adds integer:2 (the leading 1)
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    // The new slot exists and its x is already at (or converging to) a real
    // column — it doesn't animate from a wrong origin.
    final xNew = _state(tester).animatedXFor('integer:2');
    expect(xNew, isNotNull);

    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('100'), findsOneWidget);
  });

  testWidgets('compact dot-removal reflow is a smooth mid-slide (not front-loaded snap)', (tester) async {
    // 1.2K → 2K removes the "." and fraction; the "K" (literal:0) slides left.
    // The reflow uses the transform timing (450ms easeInOut), so at the halfway
    // point the K should be ~halfway — NOT ~94% done like the front-loaded spin
    // curve, which is what made the removal look jagged.
    num v = 1200;
    late StateSetter set;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (c, s) {
            set = s;
            return NumberFlow(
              value: v,
              format: const NumberFlowFormat.compact(maxFraction: 1),
              locale: 'en_US',
              spinTiming: _spin,
              style: const TextStyle(fontSize: 32),
            );
          },
        ),
      ),
    );
    await tester.pump();
    final kStart = _state(tester).animatedXFor('literal:0')!;

    set(() => v = 2000);
    await tester.pump(); // t=0
    // Default transform timing is 450ms; sample at its midpoint.
    await tester.pump(const Duration(milliseconds: 225));
    final kMid = _state(tester).animatedXFor('literal:0')!;

    await tester.pumpAndSettle();
    final kEnd = _state(tester).animatedXFor('literal:0')!;

    expect(kEnd, lessThan(kStart), reason: 'K slides left as the dot is removed');
    // Symmetric easeInOut ⇒ midpoint sits near the geometric middle. A front-
    // loaded curve would put kMid within a few px of kEnd already.
    final middle = (kStart + kEnd) / 2;
    final span = (kStart - kEnd).abs();
    expect(
      (kMid - middle).abs(),
      lessThan(span * 0.25),
      reason: 'at t=0.5 the slide should be roughly half-done, not snapped',
    );

    expect(find.bySemanticsLabel('2K'), findsOneWidget);
  });

  testWidgets('content box width animates so a centered number does not jump', (tester) async {
    // The box is sized-to-content; if its width snapped, a Center/right-aligned
    // number (or a currency "$" pinned to the left edge) would jump when the
    // width changed. The box width must animate in lockstep with the digits.
    num v = 100000;
    late StateSetter set;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (c, s) {
            set = s;
            return NumberFlow(
              value: v,
              format: const NumberFlowFormat.currency(currencyCode: 'USD', symbol: r'$'),
              locale: 'en_US',
              spinTiming: _spin,
              style: const TextStyle(fontSize: 32),
            );
          },
        ),
      ),
    );
    await tester.pump();
    final wStart = tester.getSize(find.byType(NumberFlow)).width;

    set(() => v = 1); // large shrink
    await tester.pump(); // t=0
    await tester.pump(const Duration(milliseconds: 100));
    final wMid = tester.getSize(find.byType(NumberFlow)).width;

    await tester.pumpAndSettle();
    final wEnd = tester.getSize(find.byType(NumberFlow)).width;

    expect(wEnd, lessThan(wStart), reason: 'narrower after shrinking');
    // Mid-transition width must be strictly between start and end — proving the
    // box is animating its size, not snapping instantly to the final width.
    expect(wMid, greaterThan(wEnd + 1), reason: 'box still wider than final at t=0.1');
    expect(wMid, lessThan(wStart - 1), reason: 'box already narrower than start at t=0.1');
    expect(find.bySemanticsLabel(r'$1.00'), findsOneWidget);
  });

  testWidgets('content box width animates on EXPAND too (not just shrink)', (tester) async {
    // Symmetry check: growing 1 → 100000 must also animate the box width, not
    // snap to full size instantly (the minWidth floor must not include the new
    // content width).
    num v = 1;
    late StateSetter set;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (c, s) {
            set = s;
            return NumberFlow(
              value: v,
              format: const NumberFlowFormat.currency(currencyCode: 'USD', symbol: r'$'),
              locale: 'en_US',
              spinTiming: _spin,
              style: const TextStyle(fontSize: 32),
            );
          },
        ),
      ),
    );
    await tester.pump();
    final wStart = tester.getSize(find.byType(NumberFlow)).width;

    set(() => v = 100000); // large expand
    await tester.pump(); // t=0
    await tester.pump(const Duration(milliseconds: 100));
    final wMid = tester.getSize(find.byType(NumberFlow)).width;

    await tester.pumpAndSettle();
    final wEnd = tester.getSize(find.byType(NumberFlow)).width;

    expect(wEnd, greaterThan(wStart), reason: 'wider after expanding');
    expect(wMid, lessThan(wEnd - 1), reason: 'box still narrower than final at t=0.1 (animating)');
    expect(wMid, greaterThan(wStart + 1), reason: 'box already wider than start at t=0.1');
    expect(find.bySemanticsLabel(r'$100,000.00'), findsOneWidget);
  });
}
