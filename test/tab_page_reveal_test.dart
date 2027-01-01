import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/widgets/tab_page_reveal.dart';

void main() {
  testWidgets(
    'tab reveals preserve the child and finish after rapid switches',
    (tester) async {
      var active = false;
      var direction = 1;
      late StateSetter update;
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return TabPageReveal(
                active: active,
                direction: direction,
                child: const _Counter(),
              );
            },
          ),
        ),
      );
      await tester.tap(find.text('0'));
      await tester.pump();
      update(() => active = true);
      await tester.pump();
      expect(
        tester
            .widget<SlideTransition>(
              find
                  .descendant(
                    of: find.byType(TabPageReveal),
                    matching: find.byType(SlideTransition),
                  )
                  .first,
            )
            .position
            .value
            .dx,
        greaterThan(0),
      );
      await tester.pump(const Duration(milliseconds: 60));
      update(() => active = false);
      await tester.pump();
      update(() {
        active = true;
        direction = -1;
      });
      await tester.pump();
      expect(
        tester
            .widget<SlideTransition>(
              find
                  .descendant(
                    of: find.byType(TabPageReveal),
                    matching: find.byType(SlideTransition),
                  )
                  .first,
            )
            .position
            .value
            .dx,
        lessThan(0),
      );
      await tester.pump(const Duration(milliseconds: 250));
      expect(
        tester
            .widget<SlideTransition>(
              find
                  .descendant(
                    of: find.byType(TabPageReveal),
                    matching: find.byType(SlideTransition),
                  )
                  .first,
            )
            .position
            .value,
        Offset.zero,
      );
      expect(find.text('1'), findsOneWidget);
    },
  );

  testWidgets('tab reveal respects reduced motion', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: TabPageReveal(active: true, direction: 1, child: Text('Tab')),
        ),
      ),
    );
    expect(
      tester
          .widget<SlideTransition>(
            find
                .descendant(
                  of: find.byType(TabPageReveal),
                  matching: find.byType(SlideTransition),
                )
                .first,
          )
          .position
          .value,
      Offset.zero,
    );
  });
}

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int count = 0;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => setState(() => count++),
    child: Text('$count'),
  );
}
