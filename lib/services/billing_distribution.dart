import 'package:flutter/foundation.dart';

/// Play builds use Play Billing. Direct APKs use Razorpay.
class BillingDistribution {
  BillingDistribution._();

  static const githubDirectBuild = bool.fromEnvironment(
    'MACROSNAP_GITHUB_DIRECT_BILLING',
    defaultValue: false,
  );

  static bool get android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  static bool get razorpayCheckoutSupported => android && githubDirectBuild;
  static bool get playBillingSupported => android && !githubDirectBuild;
  static Future<bool> permitsThisInstall() async => razorpayCheckoutSupported;
}
