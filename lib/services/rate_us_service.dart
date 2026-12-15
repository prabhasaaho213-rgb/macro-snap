import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'crash_reporting.dart';

/// Opens MacroSnap's Google Play listing or its ratings and reviews section.
class RateUsService {
  static const String _packageName = 'com.macrosnap.macro_snap';

  /// Set once the user has actually been taken to the store page.
  static const String _ratedKey = 'rate_done';

  static const MethodChannel _launcher = MethodChannel('macrosnap/launcher');

  /// Opens the Play Store listing for MacroSnap.
  static Future<bool> openPlayStore({bool showReviews = false}) async {
    final web = Uri.https('play.google.com', '/store/apps/details', {
      'id': _packageName,
      if (showReviews) 'showAllReviews': 'true',
    });

    // 1) Native explicit intent (Play Store package only).
    try {
      final opened = await _launcher.invokeMethod<bool>(
        'openPlayStore',
        showReviews ? {'showReviews': true} : null,
      );
      if (opened == true) return true;
    } on PlatformException catch (e) {
      logDiagnostic('Play Store channel failed: $e');
    } on MissingPluginException {
      // Channel absent (tests / non-Android) — use url_launcher below.
    }

    // Keep the review request on Google Play even without the native launcher.
    if (!showReviews) {
      try {
        final opened = await launchUrl(
          Uri.parse('market://details?id=$_packageName'),
          mode: LaunchMode.externalApplication,
        );
        if (opened) return true;
      } catch (e, st) {
        logError('RateUsService.openPlayStore (market)', e, st);
      }
    }

    try {
      return await launchUrl(web, mode: LaunchMode.externalApplication);
    } catch (e, st) {
      logError('RateUsService.openPlayStore (web)', e, st);
    }
    return false;
  }

  /// Requests the reviews section for the Settings action.
  static Future<bool> rateNowFromSettings() async {
    final opened = await openPlayStore(showReviews: true);
    if (opened) await prefsMarkRated();
    return opened;
  }

  static Future<void> prefsMarkRated() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_ratedKey, true);
    } catch (e, st) {
      logError('RateUsService.prefsMarkRated', e, st);
    }
  }
}
