import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/services/rate_us_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Rate Us requests reviews and the general store action does not',
    () async {
      SharedPreferences.setMockInitialValues({});
      const channel = MethodChannel('macrosnap/launcher');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      expect(await RateUsService.rateNowFromSettings(), isTrue);
      expect(await RateUsService.openPlayStore(), isTrue);
      expect(calls.map((call) => call.method), [
        'openPlayStore',
        'openPlayStore',
      ]);
      expect(calls[0].arguments, {'showReviews': true});
      expect(calls[1].arguments, isNull);
    },
  );
}
