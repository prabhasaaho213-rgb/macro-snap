import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/services/billing_distribution.dart';

void main() {
  test('direct Razorpay is limited to the separate non-Play build', () {
    expect(
      BillingDistribution.permitsDirect(
        githubBuild: false,
        installerStore: null,
      ),
      isFalse,
    );
    expect(
      BillingDistribution.permitsDirect(
        githubBuild: true,
        installerStore: 'com.android.vending',
      ),
      isFalse,
    );
    expect(
      BillingDistribution.permitsDirect(
        githubBuild: true,
        installerStore: null,
      ),
      isTrue,
    );
    expect(
      BillingDistribution.permitsDirect(
        githubBuild: true,
        installerStore: 'com.google.android.packageinstaller',
      ),
      isTrue,
    );
  });
}
