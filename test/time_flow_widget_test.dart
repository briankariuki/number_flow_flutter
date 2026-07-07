// Widget tests for TimeFlow: rendering, a11y label, ticking updates, 12h/24h,
// countdown, centiseconds, and the Duration/DateTime constructors.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:number_flow_flutter/number_flow_flutter.dart';

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(
    body: Center(child: Directionality(textDirection: TextDirection.ltr, child: child)),
  ),
);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 80; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  await tester.pump(const Duration(seconds: 2));
}

void main() {
  testWidgets('renders 24h HH:MM with a11y label', (tester) async {
    await tester.pumpWidget(
      _host(const TimeFlow(hours: 14, minutes: 30, style: TextStyle(fontSize: 40))),
    );
    await tester.pump();
    expect(find.bySemanticsLabel('14:30'), findsOneWidget);
    expect(tester.getSize(find.byType(TimeFlow)).width, greaterThan(0));
  });

  testWidgets('12h format shows AM/PM', (tester) async {
    await tester.pumpWidget(
      _host(const TimeFlow(hours: 14, minutes: 30, is24Hour: false, padHours: false)),
    );
    await tester.pump();
    expect(find.bySemanticsLabel('2:30 PM'), findsOneWidget);
  });

  testWidgets('midnight 12h -> 12:00 AM', (tester) async {
    await tester.pumpWidget(
      _host(const TimeFlow(hours: 0, minutes: 0, is24Hour: false, padHours: false)),
    );
    await tester.pump();
    expect(find.bySemanticsLabel('12:00 AM'), findsOneWidget);
  });

  testWidgets('countdown MM:SS (no hours)', (tester) async {
    await tester.pumpWidget(
      _host(const TimeFlow(minutes: 5, seconds: 30, style: TextStyle(fontSize: 40))),
    );
    await tester.pump();
    expect(find.bySemanticsLabel('05:30'), findsOneWidget);
  });

  testWidgets('seconds tick animates and updates label', (tester) async {
    int s = 58;
    late StateSetter set;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (c, st) {
            set = st;
            return TimeFlow(minutes: 12, seconds: s, style: const TextStyle(fontSize: 40));
          },
        ),
      ),
    );
    await tester.pump();
    expect(find.bySemanticsLabel('12:58'), findsOneWidget);
    set(() => s = 59);
    await _settle(tester);
    expect(find.bySemanticsLabel('12:59'), findsOneWidget);
    // Wrap 59 -> 00 (m1 stays, s digits roll).
    set(() => s = 0);
    await _settle(tester);
    expect(find.bySemanticsLabel('12:00'), findsOneWidget);
  });

  testWidgets('centiseconds render as .CC', (tester) async {
    await tester.pumpWidget(
      _host(const TimeFlow(minutes: 5, seconds: 30, centiseconds: 88)),
    );
    await tester.pump();
    expect(find.bySemanticsLabel('05:30.88'), findsOneWidget);
  });

  testWidgets('TimeFlow.duration builds MM:SS by default', (tester) async {
    await tester.pumpWidget(
      _host(TimeFlow.duration(const Duration(minutes: 3, seconds: 7))),
    );
    await tester.pump();
    expect(find.bySemanticsLabel('03:07'), findsOneWidget);
  });

  testWidgets('TimeFlow.duration shows hours when present', (tester) async {
    await tester.pumpWidget(
      _host(TimeFlow.duration(const Duration(hours: 1, minutes: 2, seconds: 3))),
    );
    await tester.pump();
    expect(find.bySemanticsLabel('01:02:03'), findsOneWidget);
  });

  testWidgets('TimeFlow.dateTime builds a wall clock', (tester) async {
    await tester.pumpWidget(
      _host(TimeFlow.dateTime(DateTime(2026, 1, 1, 9, 5))),
    );
    await tester.pump();
    expect(find.bySemanticsLabel('09:05'), findsOneWidget);
  });

  testWidgets('hours 9 -> 10 adds a digit and settles', (tester) async {
    int h = 9;
    late StateSetter set;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (c, st) {
            set = st;
            return TimeFlow(hours: h, minutes: 0, padHours: false, style: const TextStyle(fontSize: 40));
          },
        ),
      ),
    );
    await tester.pump();
    expect(find.bySemanticsLabel('9:00'), findsOneWidget);
    set(() => h = 10);
    await _settle(tester);
    expect(find.bySemanticsLabel('10:00'), findsOneWidget);
  });
}
