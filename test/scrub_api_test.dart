// NumberFlow.scrub drives the display from a ValueListenable<num>.
// A tick that only changes digit values must NOT trigger a widget rebuild
// (structure unchanged) yet must still roll the changed digits and update the
// a11y label; a tick that changes the digit count (e.g. 99 -> 100) rebuilds.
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

FlowRenderMixin _flowState(WidgetTester tester) => tester.state(find.byType(NumberFlow)) as FlowRenderMixin;

Set<String> _animating(WidgetTester tester) => _flowState(tester).animatingDigitKeys;

int _buildCount(WidgetTester tester) => _flowState(tester).flowBuildCount;

void main() {
  testWidgets('scrub renders the notifier value and updates label', (tester) async {
    final n = ValueNotifier<num>(42);
    addTearDown(n.dispose);
    await tester.pumpWidget(_host(NumberFlow.scrub(value: n, locale: 'en_US')));
    await tester.pump();
    expect(find.bySemanticsLabel('42'), findsOneWidget);

    n.value = 43;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.bySemanticsLabel('43'), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('43'), findsOneWidget);
  });

  testWidgets('scrub tick with same digit count does not rebuild the widget', (tester) async {
    final n = ValueNotifier<num>(420);
    addTearDown(n.dispose);
    await tester.pumpWidget(
      _host(
        NumberFlow.scrub(
          value: n,
          locale: 'en_US',
          style: const TextStyle(fontSize: 32),
          tabularNums: true, // stable widths so same-count ticks never relayout
        ),
      ),
    );
    await tester.pump();

    final before = _buildCount(tester);

    // Change only digit values (no count change): 420 -> 421 -> 429.
    n.value = 421;
    await tester.pump(const Duration(milliseconds: 16));
    n.value = 429;
    await tester.pump(const Duration(milliseconds: 16));

    expect(_buildCount(tester), before, reason: 'same-digit-count scrub ticks must not rebuild');

    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('429'), findsOneWidget);
  });

  testWidgets('scrub tick that changes digit count rebuilds and re-lays out', (tester) async {
    final n = ValueNotifier<num>(99);
    addTearDown(n.dispose);
    await tester.pumpWidget(
      _host(NumberFlow.scrub(value: n, locale: 'en_US', style: const TextStyle(fontSize: 32), tabularNums: true)),
    );
    await tester.pump();
    final w99 = tester.getSize(find.byType(NumberFlow)).width;
    final before = _buildCount(tester);

    n.value = 100; // adds a digit -> structural change
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    expect(_buildCount(tester), greaterThan(before), reason: 'digit-count change must rebuild');

    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('100'), findsOneWidget);
    final w100 = tester.getSize(find.byType(NumberFlow)).width;
    expect(w100, greaterThan(w99), reason: 'wider content after gaining a digit');
  });

  testWidgets('scrub only rolls the digits that changed', (tester) async {
    final n = ValueNotifier<num>(41234);
    addTearDown(n.dispose);
    await tester.pumpWidget(_host(NumberFlow.scrub(value: n, locale: 'en_US', style: const TextStyle(fontSize: 32))));
    await tester.pump();

    n.value = 41235;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(_animating(tester), {'integer:0'});

    await tester.pumpAndSettle();
  });

  testWidgets('swapping the notifier moves the listener', (tester) async {
    final a = ValueNotifier<num>(1);
    final b = ValueNotifier<num>(2);
    addTearDown(a.dispose);
    addTearDown(b.dispose);
    late StateSetter setOuter;
    var useA = true;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (c, st) {
            setOuter = st;
            return NumberFlow.scrub(value: useA ? a : b, locale: 'en_US');
          },
        ),
      ),
    );
    await tester.pump();
    expect(find.bySemanticsLabel('1'), findsOneWidget);

    setOuter(() => useA = false);
    await tester.pump();
    expect(find.bySemanticsLabel('2'), findsOneWidget);

    // The old notifier must no longer drive the widget.
    b.value = 7;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.bySemanticsLabel('7'), findsOneWidget);

    a.value = 999; // detached — should be ignored
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('7'), findsOneWidget);
  });

  testWidgets('fast forward scrub across digit-count boundaries shows new digits immediately', (tester) async {
    // Dragging 1 -> 150 quickly adds integer:1 then integer:2. During a scrub
    // these must appear at FULL opacity right away (they're being dragged into
    // view), not fade in slowly — otherwise a fast forward drag shows only the
    // ones digit until the roll settles.
    final n = ValueNotifier<num>(1);
    addTearDown(n.dispose);
    await tester.pumpWidget(
      _host(
        NumberFlow.scrub(
          value: n,
          locale: 'en_US',
          tabularNums: true,
          spinTiming: const TimingConfig(duration: Duration(milliseconds: 900), curve: NumberFlowCurve()),
          style: const TextStyle(fontSize: 32),
        ),
      ),
    );
    await tester.pump();
    final s = _flowState(tester);

    for (final v in [8, 23, 47, 88, 120, 150]) {
      n.value = v;
      await tester.pump(const Duration(milliseconds: 8)); // fast drag frame gap
    }

    // Both newly-appeared leading digits are fully opaque immediately, even
    // though the drag is still mid-roll.
    expect(s.opacityFor('integer:1'), 1.0);
    expect(s.opacityFor('integer:2'), 1.0);
    // And they're rolling to their target, not snapped.
    expect(_animating(tester), containsAll(<String>{'integer:1', 'integer:2'}));

    // Critically, the digits occupy DISTINCT columns during the drag — they must
    // not pile up at the same x while the slide "catches up" (a fast drag issues
    // ticks faster than a slide could progress, so x snaps to its column). For a
    // 3-digit tabular number: ones rightmost, hundreds leftmost, all separated.
    final x0 = s.animatedXFor('integer:0')!;
    final x1 = s.animatedXFor('integer:1')!;
    final x2 = s.animatedXFor('integer:2')!;
    expect(x0, greaterThan(x1), reason: 'ones sits right of tens');
    expect(x1, greaterThan(x2), reason: 'tens sits right of hundreds');
    // Columns are a full digit width apart (no overlap).
    expect((x0 - x1).abs(), greaterThan(8), reason: 'ones/tens not overlapping');
    expect((x1 - x2).abs(), greaterThan(8), reason: 'tens/hundreds not overlapping');

    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('150'), findsOneWidget);
  });

  testWidgets('discrete (non-scrub) change still fades a new digit in', (tester) async {
    // The scrub "no enter fade" behavior must NOT leak into the normal
    // value-prop path: a discrete 9 -> 10 still fades the new digit in from a
    // partly-visible start.
    num value = 9;
    late StateSetter set;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (c, s) {
            set = s;
            return NumberFlow(value: value, locale: 'en_US', style: const TextStyle(fontSize: 32));
          },
        ),
      ),
    );
    await tester.pump();
    set(() => value = 10);
    await tester.pump();
    final o = _flowState(tester).opacityFor('integer:1')!;
    expect(o, lessThan(1.0), reason: 'discrete enter still fades (starts below full opacity)');
    await tester.pumpAndSettle();
  });
}
