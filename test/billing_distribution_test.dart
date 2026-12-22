import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/services/billing_distribution.dart';

void main() {
  test('default Android distribution uses Play Billing only', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    expect(BillingDistribution.playBillingSupported, isTrue);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(BillingDistribution.playBillingSupported, isFalse);
  });
}
