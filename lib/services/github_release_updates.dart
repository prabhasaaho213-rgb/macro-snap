import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'billing_distribution.dart';

/// Stable release tags use vMAJOR.MINOR.PATCH. Ignore other tag formats.
List<int>? releaseVersionParts(String version) {
  final match = RegExp(r'^v?(\d+)\.(\d+)\.(\d+)$').firstMatch(version.trim());
  if (match == null) return null;
  final parts = [for (var i = 1; i <= 3; i++) int.tryParse(match.group(i)!)];
  if (parts.any((part) => part == null)) return null;
  return parts.cast<int>();
}

bool isNewerRelease(String candidate, String installed) {
  final a = releaseVersionParts(candidate);
  final b = releaseVersionParts(installed);
  if (a == null || b == null) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return a[i] > b[i];
  }
  return false;
}

class GitHubReleaseUpdates {
  GitHubReleaseUpdates._();

  static const releasePage =
      'https://github.com/prabhasaaho213-rgb/macro-snap/releases/latest';
  static const _endpoint =
      'https://api.github.com/repos/prabhasaaho213-rgb/macro-snap/releases/latest';
  static const _checkedAt = 'github_release_checked_at';
  static const _attemptedAt = 'github_release_attempted_at';
  static const _latest = 'github_release_latest';
  static const _dismissed = 'github_release_dismissed';

  static Future<String?> availableVersion() async {
    if (!BillingDistribution.githubDirectBuild) return null;
    try {
      final installed = (await PackageInfo.fromPlatform()).version;
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now().millisecondsSinceEpoch;
      final last = prefs.getInt(_checkedAt);
      final age = last == null ? null : now - last;
      final attempt = prefs.getInt(_attemptedAt);
      final attemptAge = attempt == null ? null : now - attempt;
      final recentlyAttempted =
          attemptAge != null &&
          attemptAge >= 0 &&
          attemptAge < const Duration(minutes: 30).inMilliseconds;
      if (!recentlyAttempted &&
          (age == null ||
              age < 0 ||
              age >= const Duration(hours: 6).inMilliseconds)) {
        await prefs.setInt(_attemptedAt, now);
        final response = await http
            .get(
              Uri.parse(_endpoint),
              headers: const {'Accept': 'application/vnd.github+json'},
            )
            .timeout(const Duration(seconds: 8));
        if (response.statusCode != 200) return null;
        final data = jsonDecode(response.body);
        if (data is! Map ||
            data['draft'] == true ||
            data['prerelease'] == true) {
          return null;
        }
        final tag = data['tag_name'];
        final assets = data['assets'];
        final hasApk =
            assets is List &&
            assets.any(
              (asset) =>
                  asset is Map &&
                  asset['name'] is String &&
                  (asset['name'] as String).toLowerCase().endsWith('.apk') &&
                  asset['state'] == 'uploaded',
            );
        final latest =
            tag is String && releaseVersionParts(tag) != null && hasApk
            ? tag
            : '';
        await prefs.setString(_latest, latest);
        await prefs.setInt(_checkedAt, now);
      }
      final latest = prefs.getString(_latest) ?? '';
      if (latest == prefs.getString(_dismissed)) return null;
      return isNewerRelease(latest, installed) ? latest : null;
    } catch (_) {
      // Offline, rate-limited, or missing platform plugins must not block use.
      return null;
    }
  }

  static Future<void> dismiss(String version) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_dismissed, version);
  }

  static Future<bool> openRelease() async {
    if (!BillingDistribution.githubDirectBuild) return false;
    try {
      return await launchUrl(
        Uri.parse(releasePage),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      return false;
    }
  }
}
