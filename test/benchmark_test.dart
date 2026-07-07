// Performance benchmark harness for the renderer. Not a pass/fail gate — it
// prints wall-clock timings so we can measure BEFORE/AFTER optimization work.
//
// Run:  flutter test test/benchmark_test.dart --plain-name bench
//
// Metrics:
//   1. paint() cost — repeated paint() of a single number mid-roll (isolates the
//      painter hot path: saveLayer/mask/paragraph/allocs).
//   2. grid pump cost — pumping a grid of N animating NumberFlows across frames
//      (end-to-end: rebuild + layout + paint for many instances).
//   3. scrub tick cost — rapid value changes through a scrub notifier.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:number_flow_flutter/number_flow_flutter.dart';

const _style = TextStyle(fontFamily: 'Roboto', fontSize: 40, color: Colors.black);
const _spin = TimingConfig(duration: Duration(milliseconds: 800), curve: NumberFlowCurve());

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(
    body: Center(
      child: Directionality(textDirection: TextDirection.ltr, child: child),
    ),
  ),
);

/// Times [body] over [iterations] runs (after a warmup) and prints µs/op.
void _time(String label, int iterations, void Function() body) {
  for (var i = 0; i < 200; i++) {
    body(); // warmup / JIT
  }
  final sw = Stopwatch()..start();
  for (var i = 0; i < iterations; i++) {
    body();
  }
  sw.stop();
  final perOp = sw.elapsedMicroseconds / iterations;
  // ignore: avoid_print
  print(
    'BENCH  $label:  ${perOp.toStringAsFixed(2)} µs/op  '
    '(${sw.elapsedMilliseconds} ms / $iterations)',
  );
}

void main() {
  testWidgets('bench: single-number paint() cost mid-roll', (tester) async {
    num v = 12345;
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
              spring: NumberFlowSpring.ios, // exercises motion blur + stagger path
              style: _style,
            );
          },
        ),
      ),
    );
    await tester.pump();
    // Kick a roll so wheels are mid-animation (worst case: blur layers active).
    set(() => v = 67890);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));

    // Grab the live painter and its size, then hammer paint() into a recorder.
    final cp = tester.widget<CustomPaint>(
      find.descendant(of: find.byType(NumberFlow), matching: find.byType(CustomPaint)).first,
    );
    final painter = cp.painter!;
    final size = tester.getSize(find.byType(CustomPaint).first);

    _time('single paint() mid-roll', 2000, () {
      final rec = ui.PictureRecorder();
      final canvas = Canvas(rec);
      painter.paint(canvas, size);
      rec.endRecording().dispose();
    });

    await tester.pumpAndSettle();
  });

  testWidgets('bench: unmasked settled paint() cost', (tester) async {
    await tester.pumpWidget(_host(const NumberFlow(value: 12345, mask: false, locale: 'en_US', style: _style)));
    await tester.pump();
    final cp = tester.widget<CustomPaint>(
      find.descendant(of: find.byType(NumberFlow), matching: find.byType(CustomPaint)).first,
    );
    final painter = cp.painter!;
    final size = tester.getSize(find.byType(CustomPaint).first);

    _time('single paint() settled unmasked', 4000, () {
      final rec = ui.PictureRecorder();
      final canvas = Canvas(rec);
      painter.paint(canvas, size);
      rec.endRecording().dispose();
    });
  });

  testWidgets('bench: grid of 30 animating numbers — pump cost', (tester) async {
    final values = List<num>.generate(30, (i) => 1000 + i);
    late StateSetter set;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (c, s) {
            set = s;
            return SizedBox(
              width: 900,
              height: 600,
              child: GridView.count(
                crossAxisCount: 5,
                children: [
                  for (final v in values)
                    Center(
                      child: NumberFlow(value: v, locale: 'en_US', spinTiming: _spin, style: _style),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Change all values, then time the animation frames.
    set(() {
      for (var i = 0; i < values.length; i++) {
        values[i] = 5000 + i * 7;
      }
    });

    final sw = Stopwatch()..start();
    const frames = 60;
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    sw.stop();
    // ignore: avoid_print
    print(
      'BENCH  grid(30) animate:  ${(sw.elapsedMicroseconds / frames).toStringAsFixed(1)} µs/frame  '
      '(${sw.elapsedMilliseconds} ms / $frames frames)',
    );

    await tester.pumpAndSettle();
  });

  testWidgets('bench: scrub 200 ticks', (tester) async {
    final n = ValueNotifier<num>(0);
    addTearDown(n.dispose);
    await tester.pumpWidget(
      _host(
        NumberFlow.scrub(
          value: n,
          format: const NumberFlowFormat.currency(currencyCode: 'USD', symbol: r'$'),
          locale: 'en_US',
          spinTiming: _spin,
          tabularNums: true,
          style: _style,
        ),
      ),
    );
    await tester.pump();

    final sw = Stopwatch()..start();
    const ticks = 200;
    for (var i = 0; i < ticks; i++) {
      n.value = i * 5;
      await tester.pump(const Duration(milliseconds: 8));
    }
    sw.stop();
    // ignore: avoid_print
    print(
      'BENCH  scrub 200 ticks:  ${(sw.elapsedMicroseconds / ticks).toStringAsFixed(1)} µs/tick  '
      '(${sw.elapsedMilliseconds} ms / $ticks)',
    );

    await tester.pumpAndSettle();
  });
}
