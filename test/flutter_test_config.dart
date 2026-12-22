import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Unit and widget tests have no Android host. Start with an empty journal;
/// setup-specific tests can replace this handler to exercise failure paths.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('macrosnap/setup_journal');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  setUp(() {
    final records = <String, String>{};
    messenger.setMockMethodCallHandler(channel, (call) async {
      final args = call.arguments as Map;
      final key = args['key'] as String;
      switch (call.method) {
        case 'read':
          return records[key] ?? 'null';
        case 'write':
          records[key] = args['value'] as String;
          return null;
        case 'clearIfUnchanged':
          if (records[key] != args['value']) return false;
          records[key] = 'null';
          return true;
        case 'clear':
          records[key] = 'null';
          return null;
        case 'importIfAbsent':
          return records.putIfAbsent(key, () => args['value'] as String);
        default:
          throw MissingPluginException();
      }
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));
  await testMain();
}
