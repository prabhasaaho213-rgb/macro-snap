import 'dart:async';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'auth_http.dart';
import 'crash_reporting.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'gemini_service.dart';
import 'subscription_service.dart';

/// How a purchase attempt ended.
enum PaymentOutcome {
  /// The backend verified the payment and Pro is active.
  success,

  /// The user closed checkout without paying — not an error worth alarming
  /// them with.
  cancelled,

  /// The attempt did not go through.
  failed,

  /// The account's email must be verified before checkout can start.
  emailVerificationRequired,

  /// Money may still be on its way: the hosted page was opened, or the bank /
  /// webhook has not confirmed yet. Pro switches on by itself when it does.
  pending,
}

class PaymentResult {
  final PaymentOutcome outcome;
  final String? message;

  const PaymentResult(this.outcome, [this.message]);

  const PaymentResult.success()
    : outcome = PaymentOutcome.success,
      message = null;
  const PaymentResult.cancelled()
    : outcome = PaymentOutcome.cancelled,
      message = null;
  const PaymentResult.pending([this.message])
    : outcome = PaymentOutcome.pending;
  const PaymentResult.failed(this.message) : outcome = PaymentOutcome.failed;

  const PaymentResult.emailVerificationRequired()
    : outcome = PaymentOutcome.emailVerificationRequired,
      message = 'Verify your email to continue with checkout.';
}

class _CheckoutStartException implements Exception {
  const _CheckoutStartException(this.result);
  final PaymentResult result;
}

class RazorpayService {
  static final Razorpay _razorpay = Razorpay();
  static const _checkoutChannel = MethodChannel('razorpay_flutter');
  static bool _initialized = false;

  /// The open checkout, if any. `null` means no purchase is in flight, so
  /// late plugin callbacks (a sheet dismissed after the screen was left) are
  /// dropped instead of reviving a stale flow.
  static Completer<PaymentResult>? _pending;

  /// The subscription currently being paid for — needed by the hosted-page
  /// fallback and by the verify call when the SDK omits the id.
  static String? _subscriptionId;
  static Uri? _checkoutUrl;

  /// True while a purchase is still being *set up* (server call + sheet open).
  /// A second tap in that window used to create a second Razorpay subscription
  /// for the same user, which is one of the ways a person can be charged twice.
  static bool _starting = false;

  /// Test seams. Both default to the real network calls; tests replace them so
  /// the no-double-charge guards can be exercised without a device or keys.
  @visibleForTesting
  static Future<Map<String, dynamic>> Function({required String name})?
  createSubscriptionForTest;
  @visibleForTesting
  static Future<bool> Function()? refreshStatusForTest;

  /// Initialize Razorpay. Call this once in the app lifecycle.
  static void init() {
    if (_initialized) return;
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);
    _initialized = true;
  }

  /// Clean up listeners when no longer needed.
  static void dispose() {
    if (!_initialized) return;
    _razorpay.clear();
    _initialized = false;
  }

  /// Collects the selected recurring Pro plan **inside the app**.
  ///
  /// The backend creates the Razorpay subscription and hands back its id plus
  /// the public key; [Razorpay.open] then slides Razorpay's native checkout
  /// sheet over MacroSnap. The user never leaves the app, the payment happens
  /// in-place, and the result arrives here — success, cancel or failure.
  ///
  /// Previously this opened `api.razorpay.com/v1/l/subscriptions/{id}` in the
  /// system browser, which is why paying looked like being "redirected to
  /// another page": the app was backgrounded mid-purchase and the user had to
  /// find their way back.
  ///
  /// The Flutter SDK has a long-standing bug with recurring plans (error VC,
  /// "INCORRECT RECURRENCE PATTERN RULE" — razorpay/razorpay-flutter#396).
  /// If this device hits it, the flow degrades to the hosted page that is
  /// known to work rather than failing the purchase outright; either way the
  /// caller gets one [PaymentResult].
  static Future<PaymentResult> purchase({
    required String name,
    bool yearly = false,
    String? externalTransactionToken,
  }) async {
    // One purchase at a time. Retrying while a checkout is opening, or while
    // the hosted page is still being polled, must never mint a second
    // subscription — that is exactly how a "try again" tap becomes a second
    // charge for the same ₹99 monthly plan.
    if (_starting || _pending != null) {
      return const PaymentResult.pending(
        'A payment is already in progress. Finish it in the window that is '
        'open — Pro switches on by itself once it clears.',
      );
    }
    _starting = true;
    try {
      // Someone who already paid (e.g. a hosted-page payment that cleared
      // after we gave up polling) must not be charged again.
      if (await refreshStatus()) return const PaymentResult.success();

      final planType = yearly ? 'yearly' : 'monthly';
      Map<String, dynamic> created;
      try {
        created = await _createSubscription(
          name: name,
          planType: planType,
          externalTransactionToken: externalTransactionToken,
        );
      } on _CheckoutStartException catch (error) {
        return error.result;
      } on TimeoutException {
        return const PaymentResult.pending(
          'Checkout is taking longer than expected. Check your subscription '
          'status before trying again.',
        );
      } catch (error, stackTrace) {
        logError('RazorpayService.createSubscription', error, stackTrace);
        return const PaymentResult.failed(
          'Could not reach the payment server. Please check your connection.',
        );
      }
      final subscriptionId = created['subscription_id'];
      if (subscriptionId is! String || subscriptionId.isEmpty) {
        return const PaymentResult.failed('Could not start the payment.');
      }
      _subscriptionId = subscriptionId;
      _checkoutUrl = trustedCheckoutUrl(created['checkout_url']);

      final key = created['razorpay_key'];
      if (key is! String || key.isEmpty) {
        // No publishable key from the server → the native sheet cannot open.
        return await _openHostedPage();
      }

      final pending = Completer<PaymentResult>();
      _pending = pending;
      unawaited(
        _openNativeCheckout({
          'key': key,
          // Subscriptions are charged from the plan, so no amount/currency
          // here: sending them alongside subscription_id is what triggers the
          // SDK's recurrence-pattern rejection.
          'subscription_id': subscriptionId,
          'name': 'MacroSnap',
          'description': yearly
              ? 'MacroSnap Pro · ₹999/year · cancel anytime'
              : 'MacroSnap Pro · ₹99/month · cancel anytime',
          'theme': {'color': '#FF6B2B'},
          'send_sms_hash': true,
          'retry': {'enabled': true, 'max_count': 2},
        }),
      );
      // Safety valve: some SDK builds close the sheet without firing either
      // callback, which would leave the caller's button spinning forever.
      //
      // Awaited so `finally` clears `_starting` when the checkout actually
      // resolves rather than the instant the sheet opens: while this future
      // is in flight a second tap gets the "payment already in progress"
      // guard, exactly as it does in the native-sheet path (where `_pending`
      // does that job).
      return await pending.future.timeout(
        const Duration(minutes: 10),
        onTimeout: () {
          _pending = null;
          _subscriptionId = null;
          return const PaymentResult.pending(
            'No confirmation yet. If money was deducted, Pro switches on by '
            'itself within a few minutes.',
          );
        },
      );
    } finally {
      _starting = false;
    }
  }

  /// Re-asks the backend whether Pro is active yet. Used by the "pending"
  /// screen: a bank confirmation can land seconds after the sheet closes.
  static Future<bool> refreshStatus() async {
    final override = refreshStatusForTest;
    if (override != null) return override();
    try {
      final resp = await AuthHttp.get(
        Uri.parse('${GeminiService.serverUrl}/me/payment/status'),
      ).timeout(const Duration(seconds: 8));
      if (resp.statusCode != 200) return false;
      final data = jsonDecode(resp.body);
      if (data is Map && data['subscribed'] == true) {
        await SubscriptionService.instance.activate();
        return true;
      }
    } catch (e, st) {
      logError('RazorpayService.refreshStatus', e, st);
    }
    return false;
  }

  /// True when a checkout error is the known recurring-plan SDK bug, i.e. a
  /// reason to fall back to the hosted page instead of telling the user their
  /// payment failed. Kept public so the mapping is testable without a device.
  static bool looksLikeRecurrenceBug(String message) {
    final m = message.toLowerCase();
    return m.contains('recurrence') ||
        m.contains('recurring') ||
        m.contains('incorrect pattern');
  }

  // ─── Backend ───────────────────────────────────────────────────────────

  /// Creates the recurring subscription for the token's user. Identity
  /// (phone/email) is resolved server-side — only the display name travels.
  static Future<Map<String, dynamic>> _createSubscription({
    required String name,
    required String planType,
    String? externalTransactionToken,
  }) async {
    final override = createSubscriptionForTest;
    if (override != null) return override(name: name);
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw const _CheckoutStartException(
        PaymentResult.failed('Please sign in again to continue.'),
      );
    }
    final uid = user.uid;
    Future<http.Response> send() => AuthHttp.post(
      Uri.parse('${GeminiService.serverUrl}/payment/create-subscription'),
      expectedUid: uid,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'name': name,
        'plan_type': planType,
        'external_transaction_token': ?externalTransactionToken,
      }),
    ).timeout(const Duration(seconds: 20));
    final res = await retryAfterVerifiedEmail(
      send: send,
      refresh: () async {
        try {
          await user.reload();
          final current = FirebaseAuth.instance.currentUser;
          if (current == null || current.uid != uid || !current.emailVerified) {
            return false;
          }
          return (await current.getIdToken(true))?.isNotEmpty == true;
        } catch (error, stackTrace) {
          logError('RazorpayService.refreshVerifiedEmail', error, stackTrace);
          return false;
        }
      },
    );
    if (res.statusCode != 200) {
      String? code;
      try {
        final body = jsonDecode(res.body);
        if (body is Map) code = body['error'] as String?;
      } catch (_) {
        // An upstream error may have a non-JSON response.
      }
      final result = switch (res.statusCode) {
        401 => const PaymentResult.failed('Please sign in again to continue.'),
        403 when code == 'email_not_verified' =>
          const PaymentResult.emailVerificationRequired(),
        403 => const PaymentResult.failed(
          'Razorpay checkout is currently unavailable. Please try again later.',
        ),
        409 when code == 'already_subscribed' => const PaymentResult.pending(
          'This account already has Pro. Refresh your subscription status.',
        ),
        409 => const PaymentResult.pending(
          'A checkout is already in progress. Please check your subscription status before retrying.',
        ),
        429 => const PaymentResult.failed(
          'Too many attempts. Please try again later.',
        ),
        _ => const PaymentResult.failed(
          'Razorpay could not start the subscription. Please try again later.',
        ),
      };
      throw _CheckoutStartException(result);
    }
    final data = jsonDecode(res.body);
    if (data is! Map<String, dynamic>) {
      throw Exception('Unexpected response from the payment server.');
    }
    return data;
  }

  /// A 403 with this exact code occurs in authentication middleware, before
  /// subscription creation. Refresh once for an already verified account.
  @visibleForTesting
  static Future<http.Response> retryAfterVerifiedEmail({
    required Future<http.Response> Function() send,
    required Future<bool> Function() refresh,
  }) async {
    final response = await send();
    if (response.statusCode != 403) return response;
    try {
      final body = jsonDecode(response.body);
      if (body is Map &&
          body['error'] == 'email_not_verified' &&
          await refresh()) {
        return await send();
      }
    } on FormatException {
      // Leave non-JSON upstream responses unchanged.
    }
    return response;
  }

  /// Verifies the payment server-side, then switches Pro on.
  static Future<void> _verifyAndActivate(
    PaymentSuccessResponse response,
  ) async {
    final subscriptionId =
        (response.data?['razorpay_subscription_id'] as String?) ??
        _subscriptionId;
    // A subscription signature is built from the subscription id, and the field
    // used to be written as a null-aware map entry (`'...': ?subscriptionId`).
    // That spelling is not valid in every Dart the release builds use, and it
    // also silently dropped the field when the id was missing. Making the
    // absence an explicit state means both problems go away: nothing is sent
    // half-formed, and a paid user still gets Pro via the status check below.
    if (subscriptionId == null || subscriptionId.isEmpty) {
      logDiagnostic('Payment verification skipped: no subscription id');
      if (await refreshStatus()) {
        _finish(const PaymentResult.success());
        return;
      }
      _finish(
        const PaymentResult.pending(
          'We could not confirm the payment yet. If money was deducted, Pro '
          'switches on by itself within a few minutes.',
        ),
      );
      return;
    }
    bool verified = false;
    // A 202 means the payment was genuine but could not be SAVED yet, and the
    // server explains why — quoting it is far more useful than a generic
    // "could not confirm".
    String? pendingReason;
    try {
      final res = await AuthHttp.post(
        Uri.parse('${GeminiService.serverUrl}/payment/verify'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(<String, dynamic>{
          'razorpay_subscription_id': subscriptionId,
          'razorpay_payment_id': response.paymentId,
          'razorpay_signature': response.signature,
        }),
      ).timeout(const Duration(seconds: 25));
      verified = res.statusCode == 200;
      if (res.statusCode == 202) {
        final data = jsonDecode(res.body);
        if (data is Map && data['message'] is String) {
          pendingReason = data['message'] as String;
        }
      }
    } catch (e) {
      logDiagnostic('Payment verification error: $e');
    }

    if (verified) {
      try {
        await SubscriptionService.instance.activate();
      } catch (e) {
        logDiagnostic('Activation after payment failed: $e');
      }
      _finish(const PaymentResult.success());
    } else {
      // /payment/verify may be unreachable while the webhook has already
      // landed. Ask the authoritative status once before calling this
      // unconfirmed — telling a paid user "we could not confirm" is one of the
      // worst outcomes in the flow.
      if (await refreshStatus()) {
        _finish(const PaymentResult.success());
        return;
      }
      // The money may still be fine — the webhook just has not landed yet.
      _finish(
        PaymentResult.pending(
          pendingReason ??
              'We could not confirm the payment yet. If money was deducted, Pro '
                  'switches on by itself within a few minutes.',
        ),
      );
    }
  }

  /// Accept only a provider-issued HTTPS link on a Razorpay domain.
  @visibleForTesting
  static Uri? trustedCheckoutUrl(dynamic value) {
    if (value is! String) return null;
    final uri = Uri.tryParse(value);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.userInfo.isNotEmpty ||
        !(uri.host == 'rzp.io' ||
            uri.host == 'razorpay.com' ||
            uri.host.endsWith('.razorpay.com'))) {
      return null;
    }
    return uri;
  }

  // The plugin's open() is async void, so platform exceptions cannot be
  // caught by the caller. Await its Android channel response to handle launch
  // failures and preserve the same verification callbacks.
  static Future<void> _openNativeCheckout(Map<String, dynamic> options) async {
    try {
      final response = await _checkoutChannel.invokeMapMethod<dynamic, dynamic>(
        'open',
        options,
      );
      final data = response?['data'];
      if (data is! Map) {
        throw const FormatException('Invalid checkout response');
      }
      switch (response?['type']) {
        case 0:
          _handlePaymentSuccess(PaymentSuccessResponse.fromMap(data));
        case 1:
          _handlePaymentError(PaymentFailureResponse.fromMap(data));
        case 2:
          _handleExternalWallet(ExternalWalletResponse.fromMap(data));
        default:
          throw const FormatException('Unknown checkout response');
      }
    } catch (error, stackTrace) {
      logError('RazorpayService.openNativeCheckout', error, stackTrace);
      if (_pending == null) return;
      _finish(await _openHostedPage());
    }
  }

  /// Opens the hosted subscription page as the fallback path and waits for
  /// activation. Returns `pending` when the page was opened but nothing has
  /// been confirmed yet (the webhook still activates Pro later).
  static Future<PaymentResult> _openHostedPage() async {
    final uri = _checkoutUrl;
    if (uri == null) {
      return const PaymentResult.failed(
        'Razorpay checkout could not open. Please try again.',
      );
    }
    bool opened;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
    if (!opened) {
      return const PaymentResult.failed(
        'Could not open the secure payment page. Please try again.',
      );
    }
    final activated = await _pollForActivation();
    if (activated) return const PaymentResult.success();
    return const PaymentResult.pending(
      'Finish the payment in the page we opened — Pro switches on as soon as '
      'the bank confirms.',
    );
  }

  /// Polls the backend (Firestore-backed) until the user is subscribed.
  static Future<bool> _pollForActivation({
    Duration timeout = const Duration(minutes: 3),
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      try {
        final resp = await AuthHttp.get(
          Uri.parse('${GeminiService.serverUrl}/me/payment/status'),
        ).timeout(const Duration(seconds: 8));
        if (resp.statusCode == 200) {
          final data = jsonDecode(resp.body);
          if (data is Map && data['subscribed'] == true) {
            await SubscriptionService.instance.activate();
            return true;
          }
        }
      } catch (_) {
        // Network hiccup while polling — keep trying until the deadline.
      }
      await Future.delayed(const Duration(seconds: 4));
    }
    return false;
  }

  // ─── Plugin callbacks ──────────────────────────────────────────────────

  static void _handlePaymentSuccess(PaymentSuccessResponse response) {
    unawaited(_verifyAndActivate(response));
  }

  static void _handlePaymentError(PaymentFailureResponse response) {
    final message = response.message ?? '';
    final subscriptionId = _subscriptionId;

    if (looksLikeRecurrenceBug(message) && subscriptionId != null) {
      // Not the user's fault and not a failed payment — switch to the hosted
      // page in place, keeping the same completer so the caller sees one
      // continuous flow.
      logDiagnostic('SDK recurrence bug hit — falling back to hosted page');
      unawaited(_openHostedPage().then(_finish));
      return;
    }

    if (response.code == Razorpay.PAYMENT_CANCELLED) {
      _finish(const PaymentResult.cancelled());
      return;
    }
    _finish(
      PaymentResult.failed(
        message.isEmpty ? 'The payment did not go through.' : message,
      ),
    );
  }

  static void _handleExternalWallet(ExternalWalletResponse response) {
    // The sheet is still open (the user was handed off to a wallet app), so
    // there is nothing to report yet — the success/error callback follows.
    logDiagnostic('External wallet selected: ${response.walletName}');
  }

  /// Completes the in-flight purchase exactly once and clears the flow state.
  static void _finish(PaymentResult result) {
    final pending = _pending;
    _pending = null;
    _subscriptionId = null;
    _checkoutUrl = null;
    if (pending != null && !pending.isCompleted) pending.complete(result);
  }
}
