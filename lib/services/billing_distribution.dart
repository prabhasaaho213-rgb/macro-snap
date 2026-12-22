import 'package:flutter/foundation.dart';

/// Play builds use Play Billing. Direct APKs do not offer checkout.
class BillingDistribution {
  BillingDistribution._();

  // Retained to distinguish GitHub releases for update notifications.
  static const githubDirectBuild = bool.fromEnvironment(
    'MACROSNAP_GITHUB_DIRECT_BILLING',
    defaultValue: false,
  );

  static bool get android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  static bool get playBillingSupported => android && !githubDirectBuild;
}
