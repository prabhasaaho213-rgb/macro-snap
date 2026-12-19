import 'package:flutter/foundation.dart';

/// Only the separately built GitHub APK may offer direct Razorpay checkout.
/// The Play AAB is built without this flag and offers no new purchases until
/// an eligible alternative billing programme is configured.
class BillingDistribution {
  BillingDistribution._();

  static const githubDirectBuild = bool.fromEnvironment(
    'MACROSNAP_GITHUB_DIRECT_BILLING',
    defaultValue: false,
  );

  // The release workflow sets the flag only for the GitHub APK. Installer
  // attribution can be absent or changed by Android's package installer.
  static Future<bool> permitsThisInstall() async =>
      githubDirectBuild &&
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android;
}
