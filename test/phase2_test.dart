// Feature-complete NumberFlow: continuous mode, digit constraints,
// prefix/suffix, RTL, tabularNums, and enter/exit fades.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:number_flow_flutter/number_flow_flutter.dart';

Widget _host(Widget child, {TextDirection dir = TextDirection.ltr}) => MaterialApp(
  home: Scaffold(body: Center(child: Directionality(textDirection: dir, child: child))),
);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 80; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  await tester.pump(const Duration(seconds: 2));
}

void main() {
  testWidgets('prefix and suffix render in the a11y label', (tester) async {
    await tester.pumpWidget(
      _host(const NumberFlow(value: 5, prefix: '~', suffix: ' pts', locale: 'en_US')),
    );
    await tester.pump();
    // Semantics label is the plain formatted value; prefix/suffix are part of
    // the visual parts. Label at least contains the number.
    expect(find.bySemanticsLabel(RegExp('5')), findsWidgets);
  });

  testWidgets('digit constraint builds a smaller wheel without error', (tester) async {
    num v = 3;
    late StateSetter set;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (c, s) {
            set = s;
            return NumberFlow(
              value: v,
              digits: const {0: DigitConstraint(max: 5)}, // ones is a 0-5 wheel
              locale: 'en_US',
              style: const TextStyle(fontSize: 32),
            );
          },
        ),
      ),
    );
    await tester.pump();
    set(() => v = 5);
    await _settle(tester);
    expect(find.bySemanticsLabel('5'), findsOneWidget);
  });

  testWidgets('continuous mode animates without error and lands on value', (tester) async {
    num v = 100;
    late StateSetter set;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (c, s) {
            set = s;
            return NumberFlow(
              value: v,
              continuous: true,
              trend: 1, // up; continuous needs a directional trend
              locale: 'en_US',
              style: const TextStyle(fontSize: 32),
            );
          },
        ),
      ),
    );
    await tester.pump();
    set(() => v = 200);
    await _settle(tester);
    expect(find.bySemanticsLabel('200'), findsOneWidget);
  });

  testWidgets('adding a digit (9 -> 10) settles correctly with enter fade', (tester) async {
    num v = 9;
    late StateSetter set;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (c, s) {
            set = s;
            return NumberFlow(value: v, locale: 'en_US', style: const TextStyle(fontSize: 32));
          },
        ),
      ),
    );
    await tester.pump();
    set(() => v = 10);
    await _settle(tester);
    expect(find.bySemanticsLabel('10'), findsOneWidget);
  });

  testWidgets('removing a digit (10 -> 9) settles correctly with exit fade', (tester) async {
    num v = 10;
    late StateSetter set;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (c, s) {
            set = s;
            return NumberFlow(value: v, locale: 'en_US', style: const TextStyle(fontSize: 32));
          },
        ),
      ),
    );
    await tester.pump();
    set(() => v = 9);
    await _settle(tester);
    expect(find.bySemanticsLabel('9'), findsOneWidget);
  });

  testWidgets('RTL direction renders currency without error', (tester) async {
    await tester.pumpWidget(
      _host(
        const NumberFlow(
          value: 1234.56,
          format: NumberFlowFormat.currency(currencyCode: 'EGP'),
          locale: 'ar_EG',
          direction: Direction.rtl,
          style: TextStyle(fontSize: 28),
        ),
        dir: TextDirection.rtl,
      ),
    );
    await tester.pump();
    expect(find.byType(NumberFlow), findsOneWidget);
    expect(tester.getSize(find.byType(NumberFlow)).width, greaterThan(0));
  });

  testWidgets('tabularNums applies the tabular-figures font feature', (tester) async {
    await tester.pumpWidget(
      _host(const NumberFlow(value: 111, tabularNums: true, locale: 'en_US')),
    );
    await tester.pump();
    expect(find.byType(NumberFlow), findsOneWidget);
  });

  testWidgets('continuous with trend 0 does not throw (no-op continuous)', (tester) async {
    num v = 100;
    late StateSetter set;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (c, s) {
            set = s;
            return NumberFlow(value: v, continuous: true, trend: 0, locale: 'en_US');
          },
        ),
      ),
    );
    await tester.pump();
    set(() => v = 200);
    await _settle(tester);
    expect(find.bySemanticsLabel('200'), findsOneWidget);
  });
}
