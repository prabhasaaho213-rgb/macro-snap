import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/services/billing_distribution.dart';
import 'package:macro_snap/services/github_release_updates.dart';

void main() {
  test('compares stable release versions numerically', () {
    expect(isNewerRelease('v1.5.80', '1.5.9'), isTrue);
    expect(isNewerRelease('2.0.0', 'v1.99.99'), isTrue);
    expect(isNewerRelease('v1.5.78', '1.5.78'), isFalse);
    expect(isNewerRelease('v1.5.77', '1.5.78'), isFalse);
  });

  test('ignores invalid and prerelease tags', () {
    expect(releaseVersionParts('v1.5.79-beta'), isNull);
    expect(releaseVersionParts('release/v1.5.79'), isNull);
    expect(releaseVersionParts('v999999999999999999999999.0.0'), isNull);
    expect(isNewerRelease('unknown', '1.5.78'), isFalse);
  });

  test('default Play build never checks GitHub releases', () async {
    expect(BillingDistribution.githubDirectBuild, isFalse);
    expect(await GitHubReleaseUpdates.availableVersion(), isNull);
  });
}
