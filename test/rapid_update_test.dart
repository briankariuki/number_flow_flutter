// Repro for: rapid successive value changes (fast slider / randomize) drop the
// roll + x-slide animations — the number "just updates on screen".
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
  testWidgets('two value changes in the same frame still animate the second', (tester) async {
    num value = 100;
    late StateSetter setOuter;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (c, s) {
            setOuter = s;
            return NumberFlow(value: value, locale: 'en_US', spinTiming: _spin, style: const TextStyle(fontSize: 32));
          },
        ),
      ),
    );
    await tester.pump();

    // Rapid: change, pump a tiny bit (mid-roll), change again — like a fast drag.
    setOuter(() => value = 250);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40)); // mid-roll
    setOuter(() => value = 617);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    // The digits that differ between 250 and 617 must be rolling.
    expect(_state(tester).animatingDigitKeys, isNotEmpty, reason: 'second rapid change should still trigger a roll');

    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('617'), findsOneWidget);
  });

  testWidgets('newly-appearing leading digits roll in (not just fade at final value)', (tester) async {
    // An entering digit starts at 0 and rolls up to its value. A big jump like
    // 12 -> 82946 adds three leading digits; all of them
    // (plus the two that changed) must animate — otherwise a randomize/large
    // change "just updates on screen" without a roll.
    num value = 12;
    late StateSetter setOuter;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (c, s) {
            setOuter = s;
            return NumberFlow(value: value, locale: 'en_US', spinTiming: _spin, style: const TextStyle(fontSize: 32));
          },
        ),
      ),
    );
    await tester.pump();

    setOuter(() => value = 82946);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    expect(_state(tester).animatingDigitKeys, {
      'integer:0',
      'integer:1',
      'integer:2',
      'integer:3',
      'integer:4',
    }, reason: 'entering leading digits should roll in, not materialize at value');

    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('82,946'), findsOneWidget);
  });

  testWidgets('a rapid second update SNAPS the column layout (no bunched slide)', (tester) async {
    // A change arriving while the previous roll is still in flight snaps the
    // column layout instead of restarting a fresh slide — otherwise rapid
    // changes make the slides crawl and digits pile up at their old columns
    // (the "$0100" overlap bug). The digit VALUES still roll.
    num value = 1000;
    late StateSetter setOuter;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (c, s) {
            setOuter = s;
            return NumberFlow(value: value, locale: 'en_US', spinTiming: _spin, style: const TextStyle(fontSize: 32));
          },
        ),
      ),
    );
    await tester.pump();

    setOuter(() => value = 20);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40)); // first roll in flight
    setOuter(() => value = 7); // rapid second change, before the first settled
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    // The ones column should already be at its final position (snapped), not
    // crawling toward it.
    final xMid = _state(tester).animatedXFor('integer:0')!;
    await tester.pumpAndSettle();
    final xEnd = _state(tester).animatedXFor('integer:0')!;
    expect(xMid, closeTo(xEnd, 0.5), reason: 'rapid re-change snaps the column to its final position');
    expect(find.bySemanticsLabel('7'), findsOneWidget);
  });

  testWidgets('rapid randomize keeps digit columns distinct (no overlap) throughout the burst', (tester) async {
    // The "$0100" overlap bug: mashing Randomize faster than the slide settles
    // left digits piled at the same x. Assert every multi-digit frame has
    // distinct, non-overlapping columns while the burst is in flight.
    num value = 1;
    late StateSetter set;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (c, s) {
            set = s;
            return NumberFlow(
              value: value,
              locale: 'en_US',
              tabularNums: true,
              spinTiming: _spin,
              style: const TextStyle(fontSize: 32),
            );
          },
        ),
      ),
    );
    await tester.pump();
    final s = _state(tester);

    final burst = [88, 3, 470, 12, 950, 634];
    for (var i = 0; i < burst.length; i++) {
      set(() => value = burst[i]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120)); // faster than the roll/slide

      // The FIRST press starts from rest and legitimately slides; every
      // subsequent press lands while the previous roll is still running, so the
      // columns SNAP to their final layout and must never bunch/overlap.
      if (i == 0) continue;

      final digits = s.debugInputs!.parts.where((p) => p.key.startsWith('integer')).length;
      final xs = [for (var k = 0; k < digits; k++) s.animatedXFor('integer:$k')!];
      for (var k = 0; k + 1 < xs.length; k++) {
        expect(
          xs[k] - xs[k + 1],
          greaterThan(8),
          reason: 'v=${burst[i]}: integer:$k and integer:${k + 1} overlap (xs=$xs)',
        );
      }
    }

    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('634'), findsOneWidget);
  });
}
