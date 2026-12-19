import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'crash_reporting.dart';

/// Only the separately built GitHub APK may offer direct Razorpay checkout.
/// The Play AAB is built without this flag and offers no new purchases until
/// an eligible alternative billing programme is configured.
class BillingDistribution {
  BillingDistribution._();

  static const githubDirectBuild = bool.fromEnvironment(
    'MACROSNAP_GITHUB_DIRECT_BILLING',
    defaultValue: false,
  );

  @visibleForTesting
  static bool permitsDirect({
    required bool githubBuild,
    required String? installerStore,
  }) => githubBuild && installerStore != 'com.android.vending';

  static Future<bool> permitsThisInstall() async {
    if (!githubDirectBuild ||
        kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      final info = await PackageInfo.fromPlatform();
      return permitsDirect(
        githubBuild: githubDirectBuild,
        installerStore: info.installerStore,
      );
    } catch (error, stackTrace) {
      logError('BillingDistribution.permitsThisInstall', error, stackTrace);
      return false;
    }
  }
}
