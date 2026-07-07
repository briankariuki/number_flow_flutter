import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:number_flow_flutter/number_flow_flutter.dart';

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(
    body: Center(
      child: Directionality(textDirection: TextDirection.ltr, child: child),
    ),
  ),
);

void main() {
  testWidgets('spring roll settles and lands on target', (tester) async {
    num value = 111;
    late StateSetter set;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (c, s) {
            set = s;
            return NumberFlow(
              value: value,
              locale: 'en_US',
              spring: NumberFlowSpring.ios,
              style: const TextStyle(fontSize: 32),
            );
          },
        ),
      ),
    );
    await tester.pump();

    set(() => value = 222);
    await tester.pump(); // kick off spring
    // Pump through the spring settle in fixed steps (springs are asymptotic;
    // pumpAndSettle can spin forever on a never-quite-zero simulation).
    for (var i = 0; i < 120; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    // Let the (cancelable) finish timer elapse too.
    await tester.pump(const Duration(seconds: 2));

    expect(find.bySemanticsLabel('222'), findsOneWidget);
  });
}
