import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/widgets/play_update_banner.dart';

void main() {
  const methods = MethodChannel('macrosnap/play_update');
  const events = EventChannel('macrosnap/play_update/events');
  late Map<String, Object> snapshot;
  late List<String> calls;
  late MockStreamHandlerEventSink updates;

  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    snapshot = {'phase': 'available', 'version': 10550, 'flexible': true};
    calls = [];
    messenger.setMockMethodCallHandler(methods, (call) async {
      calls.add(call.method);
      return call.method == 'check' ? snapshot : true;
    });
  });

  Future<void> showBanner(WidgetTester tester) async {
    messenger.setMockStreamHandler(
      events,
      MockStreamHandler.inline(
        onListen: (_, sink) {
          updates = sink;
        },
      ),
    );
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox.expand(),
          bottomNavigationBar: PlayUpdateBanner(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  testWidgets('stays hidden when Google Play offers no update', (tester) async {
    snapshot = {'phase': 'none'};
    await showBanner(tester);
    expect(find.text('Update available'), findsNothing);
    expect(calls, ['check']);
  });

  testWidgets('shows download progress and waits for user to install', (
    tester,
  ) async {
    await showBanner(tester);
    expect(find.text('Update available'), findsOneWidget);
    await tester.tap(find.text('Update'));
    await tester.pump();

    updates.success({'phase': 'downloading', 'downloaded': 32, 'total': 64});
    await tester.pump();
    await tester.pump();
    expect(find.text('Downloading update'), findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      .5,
    );
    expect(calls, ['check', 'start']);

    updates.success({'phase': 'ready'});
    await tester.pump();
    await tester.pump();
    expect(find.text('Update ready'), findsOneWidget);
    expect(calls, ['check', 'start']);
    await tester.tap(find.text('Restart and install'));
    await tester.pump();
    expect(calls, ['check', 'start', 'complete']);
  });

  testWidgets('later hides this update but a higher version can be offered', (
    tester,
  ) async {
    await showBanner(tester);
    await tester.tap(find.text('Later'));
    await tester.pump();
    expect(find.text('Update available'), findsNothing);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump();
    expect(find.text('Update available'), findsNothing);

    snapshot = {...snapshot, 'version': 10551};
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump();
    expect(find.text('Update available'), findsOneWidget);
  });
}
