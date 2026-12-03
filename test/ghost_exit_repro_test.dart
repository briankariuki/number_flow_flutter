// Repro: a digit that is fading out gets stuck on screen (a "ghost") when the
// widget is reconciled a second time, with the same value, before the exit
// fade finishes.
//
// Regression test for the ghost-digit bug.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:number_flow_flutter/number_flow_flutter.dart';
import 'package:number_flow_flutter/src/rendering/number_flow_painter.dart';
import 'package:number_flow_flutter/src/widgets/flow_render.dart';

FlowRenderMixin _state(WidgetTester tester) => tester.state(find.byType(NumberFlow)) as FlowRenderMixin;

/// The slots the painter is actually drawing, as (key, opacity).
Map<String, double> _painted(WidgetTester tester) {
  final paint = tester.widget<CustomPaint>(
    find.descendant(of: find.byType(NumberFlow), matching: find.byType(CustomPaint)).first,
  );
  final painter = paint.painter! as NumberFlowPainter;
  return {for (final s in painter.slots) s.key: s.currentOpacity};
}

void main() {
  testWidgets('non-scrub: same-value rebuild during an exit fade leaves a ghost digit', (tester) async {
    late StateSetter set;
    var value = 15;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, s) {
            set = s;
            return NumberFlow(value: value, locale: 'en_US');
          },
        ),
      ),
    );
    await tester.pump();

    // 15 -> 5: the tens digit (integer:1) starts fading out.
    set(() => value = 5);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(_state(tester).exitingKeys, contains('integer:1'));

    // The parent rebuilds again with the SAME value, mid-fade.
    set(() {});
    await tester.pump();

    await tester.pumpAndSettle();

    final painted = _painted(tester);
    expect(
      painted.containsKey('integer:1') && painted['integer:1']! > 0,
      isFalse,
      reason: 'the exited tens digit is still painted: $painted',
    );
  });

  testWidgets('scrub: tick that drops a digit + parent rebuild leaves a ghost digit', (tester) async {
    final n = ValueNotifier<num>(15.5);
    addTearDown(n.dispose);
    late StateSetter set;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, s) {
            set = s;
            return NumberFlow.scrub(
              value: n,
              locale: 'en_US',
              prefix: 'KES',
              spring: NumberFlowSpring.ios,
              format: const NumberFlowFormat.decimal(minFraction: 2, maxFraction: 2),
            );
          },
        ),
      ),
    );
    await tester.pump();

    // Scrub release: the value drops a digit and the parent rebuilds in the
    // same frame (e.g. a ValueListenableBuilder above the NumberFlow).
    n.value = 5.5;
    set(() {});
    await tester.pump();

    await tester.pumpAndSettle();

    final painted = _painted(tester);
    expect(
      painted.containsKey('integer:1') && painted['integer:1']! > 0,
      isFalse,
      reason: 'the exited tens digit is still painted: $painted',
    );
  });
}
