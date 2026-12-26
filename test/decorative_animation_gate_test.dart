import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/widgets/decorative_animation_gate.dart';

class _Probe extends StatefulWidget {
  const _Probe(this.events);
  final List<bool> events;

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  late final gate = DecorativeAnimationGate(widget.events.add);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    gate.update(context);
  }

  @override
  void dispose() {
    gate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}

void main() {
  testWidgets('waits for push and covering routes to settle', (tester) async {
    final events = <bool>[];
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(navigatorKey: navigator, home: const Scaffold()),
    );
    await tester.pumpAndSettle();
    navigator.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => Scaffold(body: _Probe(events))),
    );
    await tester.pump();
    expect(events, isNot(contains(true)));
    await tester.pumpAndSettle();
    expect(events.last, isTrue);

    navigator.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const Scaffold()),
    );
    await tester.pumpAndSettle();
    expect(events.last, isFalse);
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(events.last, isTrue);
  });

  testWidgets('respects reduced motion and disabled tickers', (tester) async {
    final events = <bool>[];
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: TickerMode(enabled: true, child: _Probe(events)),
      ),
    );
    expect(events, isNot(contains(true)));
    await tester.pumpWidget(TickerMode(enabled: false, child: _Probe(events)));
    expect(events, isNot(contains(true)));
    await tester.pumpWidget(TickerMode(enabled: true, child: _Probe(events)));
    expect(events.last, isTrue);
  });
}
