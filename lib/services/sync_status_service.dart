import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'auth_http.dart';
import 'firebase_identity.dart';
import 'gemini_service.dart';

/// Reactive tracker for backend (cloud backup) reachability.
///
/// Cloud sync and restore operations report their results here. A successful
/// round-trip clears the recorded failure.
class SyncStatusService extends ChangeNotifier {
  SyncStatusService._();
  static final SyncStatusService instance = SyncStatusService._();

  bool _backendUnreachable = false;
  bool _dismissed = false;
  String _lastDetail = '';

  /// True when the last sync attempt recorded an undismissed failure.
  bool get backendUnreachable => _backendUnreachable && !_dismissed;

  /// Human-readable detail of the last failure (endpoint name, HTTP code).
  String get lastDetail => _lastDetail;

  /// Called by [MealSyncService] whenever a cloud request fails.
  ///
  /// Coalesces repeated reports of the same failure during bulk sync.
  void reportFailure([String detail = '']) {
    if (_backendUnreachable && !_dismissed && _lastDetail == detail) return;
    _backendUnreachable = true;
    _dismissed = false;
    _lastDetail = detail;
    notifyListeners();
  }

  /// Called by [MealSyncService] whenever a cloud request succeeds.
  void reportSuccess() {
    if (!_backendUnreachable && _lastDetail.isEmpty) return;
    _backendUnreachable = false;
    _lastDetail = '';
    notifyListeners();
  }

  /// Acknowledges the current failure until a new one is reported.
  void dismiss() {
    if (_dismissed) return;
    _dismissed = true;
    notifyListeners();
  }

  /// Re-probe the cloud on demand.
  ///
  /// The data plane is now Firestore, so for a signed-in user we probe it
  /// directly: reading the user's own `users/{uid}` doc verifies both
  /// connectivity and security-rule permissions (a missing doc reads fine
  /// without error). Guests have no Firestore docs, so we fall back to
  /// probing the AI/payments backend root, which still serves /analyze and
  /// Razorpay.
  Future<bool> probeBackend() async {
    // ── Firestore probe for signed-in users ───────────────────────────
    try {
      final uid = await FirebaseIdentity.currentUid();
      if (uid != null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .get()
            .timeout(const Duration(seconds: 8));
        reportSuccess();
        return true;
      }
    } catch (_) {
      reportFailure('Cannot reach cloud database');
      return false;
    }

    // ── Backend fallback for guests (AI + payments) ────────────────────
    try {
      // Authenticated like every other backend call (the root health check),
      // so a signed-in guest path is exercised with a token too.
      final resp = await AuthHttp.get(
        Uri.parse('${GeminiService.serverUrl}/'),
      ).timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        reportSuccess();
        return true;
      }
      reportFailure('Backend responded with HTTP ${resp.statusCode}');
      return false;
    } catch (_) {
      reportFailure('Cannot reach backup server');
      return false;
    }
  }
}
