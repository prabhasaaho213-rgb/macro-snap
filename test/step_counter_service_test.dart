import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/services/step_counter_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final service = StepCounterService.instance;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const steps = EventChannel('macrosnap/steps');
  const permissions = MethodChannel('flutter.baseflow.com/permissions/methods');
  late MockStreamHandlerEventSink sensor;
  late int starts;

  Future<void> drain() => Future<void>.delayed(Duration.zero);

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    SharedPreferences.setMockInitialValues({});
    starts = 0;
    messenger.setMockMethodCallHandler(permissions, (call) async => 1);
    messenger.setMockStreamHandler(
      steps,
      MockStreamHandler.inline(
        onListen: (_, sink) {
          starts++;
          sensor = sink;
        },
      ),
    );
    addTearDown(() async {
      await service.stop();
      messenger.setMockMethodCallHandler(permissions, null);
      debugDefaultTargetPlatformOverride = null;
    });
  });

  test(
    'detector counts the first step and preserves steps after a restart',
    () async {
      await service.start();
      sensor.success({'step': 1});
      await drain();
      expect(service.rawTodaySteps, 1);

      await service.stop();
      await service.start();
      sensor.success({'step': 1});
      await drain();
      expect(service.rawTodaySteps, 2);

      // Changing to the cumulative counter must not add previous boot steps.
      await service.stop();
      await service.start();
      sensor.success(10000);
      sensor.success(10003);
      await drain();
      expect(service.rawTodaySteps, 5);
    },
  );

  test('an unavailable sensor disconnects and can be retried', () async {
    await service.start();
    sensor.error(code: 'unavailable');
    await drain();
    expect(service.active, isFalse);
    expect(service.supported, isFalse);

    await service.start();
    expect(starts, 2);
    expect(service.active, isTrue);
    expect(service.failed, isFalse);
    sensor.success(200);
    sensor.success(207);
    await drain();
    expect(service.rawTodaySteps, 7);
  });

  test(
    'an interactive retry can follow a pending startup permission check',
    () async {
      final permissionResult = Completer<int>();
      var requests = 0;
      messenger.setMockMethodCallHandler(permissions, (call) async {
        if (call.method == 'checkPermissionStatus') {
          return permissionResult.future;
        }
        requests++;
        return {for (final permission in call.arguments as List) permission: 1};
      });
      final startup = service.start();
      final first = service.start(requestPermission: true);
      final second = service.start(requestPermission: true);
      permissionResult.complete(0);
      expect(await startup, isFalse);
      expect(await first, isTrue);
      expect(await second, isTrue);
      expect(requests, 1);
      expect(starts, 1);
    },
  );
}
