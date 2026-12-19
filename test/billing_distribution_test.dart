import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/services/billing_distribution.dart';

void main() {
  test('direct checkout requires the GitHub build on Android', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    expect(
      await BillingDistribution.permitsThisInstall(),
      BillingDistribution.githubDirectBuild,
    );
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(await BillingDistribution.permitsThisInstall(), isFalse);
  });
}
