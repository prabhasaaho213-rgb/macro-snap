import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import 'auth_http.dart';
import 'gemini_service.dart';
import 'subscription_service.dart';

class PlayBillingEvent {
  const PlayBillingEvent(this.message, {this.success = false});
  final String message;
  final bool success;
}

enum PlayProductProblem { storeUnavailable, queryFailed, noEligiblePlans }

class PlayProductException implements Exception {
  const PlayProductException(this.problem);
  final PlayProductProblem problem;
}

/// Google may express a yearly base plan as either P1Y or P12M.
bool matchesPlayBillingPeriod(String productId, String period) =>
    switch (productId) {
      PlayBillingService.monthlyId => period == 'P1M',
      PlayBillingService.yearlyId => period == 'P1Y' || period == 'P12M',
      _ => false,
    };

class PlayBillingService {
  PlayBillingService._();
  static final instance = PlayBillingService._();
  static const monthlyId = 'macrosnap_pro_monthly';
  static const yearlyId = 'macrosnap_pro_yearly';
  static const _choiceChannel = MethodChannel('macrosnap/play_choice');
  final _store = InAppPurchase.instance;
  final _events = StreamController<PlayBillingEvent>.broadcast();
  StreamSubscription<List<PurchaseDetails>>? _subscription;
  StreamSubscription<User?>? _authSubscription;
  final _waiting = <String, PurchaseDetails>{};
  Stream<PlayBillingEvent> get events => _events.stream;

  void start() {
    try {
      _authSubscription ??= FirebaseAuth.instance.authStateChanges().listen((
        user,
      ) {
        if (user == null || _waiting.isEmpty) return;
        final purchases = _waiting.values.toList();
        _waiting.clear();
        unawaited(_handle(purchases));
      });
    } catch (_) {
      // Firebase may not be initialized in tests.
    }
    _subscription ??= _store.purchaseStream.listen(
      (purchases) => unawaited(_handle(purchases)),
      onError: (Object _) => _events.add(
        const PlayBillingEvent('Google Play Billing is unavailable.'),
      ),
    );
  }

  static String accountId(String uid) =>
      sha256.convert(utf8.encode(uid)).toString();

  Future<bool> choiceAvailable() async {
    try {
      final response = await AuthHttp.get(
        Uri.parse('${GeminiService.serverUrl}/payment/google-play/choice-config'),
      ).timeout(const Duration(seconds: 8));
      return response.statusCode == 200 && jsonDecode(response.body)['enabled'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>> launchChoice(String product) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sign in before subscribing.');
    final response = await AuthHttp.post(
      Uri.parse('${GeminiService.serverUrl}/payment/google-play/account'),
      expectedUid: user.uid,
    ).timeout(const Duration(seconds: 20));
    if (response.statusCode != 204 ||
        FirebaseAuth.instance.currentUser?.uid != user.uid) {
      throw StateError('Could not prepare billing.');
    }
    final result = await _choiceChannel.invokeMapMethod<String, dynamic>('launch', {
      'product': product,
      'account': accountId(user.uid),
    });
    if (FirebaseAuth.instance.currentUser?.uid != user.uid) {
      throw StateError('Account changed during checkout.');
    }
    return result ?? const {'status': 'error'};
  }

  Future<void> verifyChoicePurchase(String token) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sign in before restoring purchases.');
    final response = await AuthHttp.post(
      Uri.parse('${GeminiService.serverUrl}/payment/google-play/verify'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'purchaseToken': token}),
      expectedUid: user.uid,
    ).timeout(const Duration(seconds: 25));
    if (response.statusCode != 200 || FirebaseAuth.instance.currentUser?.uid != user.uid) {
      throw StateError('Could not verify the purchase.');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (data['subscribed'] != true || data['pro_until'] is! String) {
      throw StateError('Subscription is not active.');
    }
    await SubscriptionService.instance.acceptVerifiedPlay(data['pro_until'] as String);
  }

  Future<Map<String, ProductDetails>> products() async {
    start();
    if (!await _store.isAvailable().timeout(const Duration(seconds: 20))) {
      throw const PlayProductException(PlayProductProblem.storeUnavailable);
    }
    final response = await _store
        .queryProductDetails({monthlyId, yearlyId})
        .timeout(const Duration(seconds: 20));
    if (response.error != null) {
      debugPrint('Play product query failed: ${response.error!.code}');
      throw const PlayProductException(PlayProductProblem.queryFailed);
    }
    // Missing IDs are distinct from returned offers that do not match our
    // recurring base-plan requirements. Never log purchase or offer tokens.
    debugPrint('Play product query: missing IDs=${response.notFoundIDs}');
    final plans = <String, ProductDetails>{};
    for (final product in response.productDetails) {
      if (product is! GooglePlayProductDetails ||
          product.subscriptionIndex == null) {
        continue;
      }
      final offers = product.productDetails.subscriptionOfferDetails;
      if (offers == null || product.subscriptionIndex! >= offers.length) {
        continue;
      }
      final offer = offers[product.subscriptionIndex!];
      // Use the recurring base plan, so an introductory offer cannot be shown
      // as the regular monthly/yearly price.
      if (offer.offerId == null &&
          offer.pricingPhases.length == 1 &&
          matchesPlayBillingPeriod(product.id, offer.pricingPhases.first.billingPeriod)) {
        plans[product.id] = product;
      } else {
        debugPrint('Play base plan rejected: ${product.id}, '
            'periods=${offer.pricingPhases.map((p) => p.billingPeriod).toList()}, '
            'discounted=${offer.offerId != null}');
      }
    }
    if (plans.isEmpty) {
      throw const PlayProductException(PlayProductProblem.noEligiblePlans);
    }
    return plans;
  }

  Future<bool> buy(ProductDetails product) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sign in before subscribing.');
    start();
    // Register before opening Play so an RTDN arriving before the purchase
    // stream can still be associated with this signed-in account.
    final response = await AuthHttp.post(
      Uri.parse('${GeminiService.serverUrl}/payment/google-play/account'),
      expectedUid: user.uid,
    ).timeout(const Duration(seconds: 20));
    if (response.statusCode != 204 ||
        FirebaseAuth.instance.currentUser?.uid != user.uid) {
      throw StateError('Could not prepare Google Play purchase. Please retry.');
    }
    return _store.buyNonConsumable(
      purchaseParam: PurchaseParam(
        productDetails: product,
        applicationUserName: accountId(user.uid),
      ),
    );
  }

  Future<void> restore() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sign in before restoring purchases.');
    start();
    await _store.restorePurchases(applicationUserName: accountId(user.uid));
  }

  Future<void> _handle(List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      if (purchase.productID != monthlyId && purchase.productID != yearlyId) {
        continue;
      }
      if (purchase.status == PurchaseStatus.pending) {
        _events.add(
          const PlayBillingEvent('Your Google Play payment is pending.'),
        );
      } else if (purchase.status == PurchaseStatus.error ||
          purchase.status == PurchaseStatus.canceled) {
        _events.add(
          PlayBillingEvent(
            purchase.status == PurchaseStatus.canceled
                ? 'Purchase cancelled.'
                : 'Google Play could not complete the purchase.',
          ),
        );
      } else if (purchase.status == PurchaseStatus.purchased ||
          purchase.status == PurchaseStatus.restored) {
        final user = FirebaseAuth.instance.currentUser;
        if (user == null) {
          _waiting[purchase.verificationData.serverVerificationData] = purchase;
          continue;
        }
        try {
          final response = await AuthHttp.post(
            Uri.parse('${GeminiService.serverUrl}/payment/google-play/verify'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'purchaseToken': purchase.verificationData.serverVerificationData,
            }),
            expectedUid: user.uid,
          ).timeout(const Duration(seconds: 25));
          if (response.statusCode != 200) {
            throw StateError('Verification failed');
          }
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          if (data['subscribed'] != true || data['pro_until'] is! String) {
            throw StateError('Subscription is not active');
          }
          if (FirebaseAuth.instance.currentUser?.uid != user.uid) continue;
          await SubscriptionService.instance.acceptVerifiedPlay(
            data['pro_until'] as String,
          );
          if (purchase.pendingCompletePurchase) {
            await _store.completePurchase(purchase);
          }
          _events.add(
            const PlayBillingEvent(
              'Subscription restored or activated.',
              success: true,
            ),
          );
        } catch (_) {
          // Leave the purchase uncompleted so Play can redeliver it for verification.
          _events.add(
            const PlayBillingEvent(
              'Could not verify your purchase. Please restore purchases to retry.',
            ),
          );
        }
      }
    }
  }
}
