import '../widgets/localized_phrase.dart';
import '../widgets/localized_text.dart';
import '../l10n/app_localizations.dart';
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import '../services/auth_http.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../ui/stitch/stitch_tokens.dart';
import '../core/haptics.dart';
import 'phone_login_screen.dart';
import '../services/gemini_service.dart';
import '../services/play_billing_service.dart';
import '../services/razorpay_service.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import '../services/subscription_service.dart';
import '../services/account_partition.dart';
import '../services/scan_gate.dart';
import 'payment_result_screen.dart' show PaymentSuccessScreen;
import '../services/crash_reporting.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key, this.loadProducts});

  /// Optional product loader for widget tests.
  final Future<Map<String, ProductDetails>> Function()? loadProducts;

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen>
    with WidgetsBindingObserver {
  String? _phone;

  /// Seeded from the plan already loaded, so the page does not paint the free
  /// layout and then swap to the Pro one.
  bool _subscribed = SubscriptionService.instance.isSubscribed;
  bool _isAdmin = SubscriptionService.instance.adminKnown == true;
  bool _submitting = false;
  bool _checking = true;
  String? _subscribedDate;
  bool _selectedYearly = false;

  /// End of a previously granted Pro window or cancelled subscription. Null
  /// for a renewing subscription and
  /// the admin's lifetime grant â€” neither has an end date to show.
  String? _proUntil;

  final _billing = PlayBillingService.instance;
  Map<String, ProductDetails> _products = {};
  bool _productsLoading = true;
  bool _choiceAvailable = false;
  PlayProductProblem? _productProblem;
  StreamSubscription<PlayBillingEvent>? _billingEvents;

  AppLocalizations get _strings =>
      AppLocalizations.of(context) ??
      lookupAppLocalizations(const Locale('en'));

  String get _selectedId => _selectedYearly
      ? PlayBillingService.yearlyId
      : PlayBillingService.monthlyId;

  String _price(bool yearly) =>
      _products[yearly
              ? PlayBillingService.yearlyId
              : PlayBillingService.monthlyId]
          ?.price ??
      (_productsLoading
          ? _strings.playPriceLoading
          : _strings.playPriceUnavailable);

  String get _productMessage => switch (_productProblem) {
    PlayProductProblem.storeUnavailable => _strings.playStoreUnavailable,
    PlayProductProblem.queryFailed => _strings.playQueryFailed,
    _ => _strings.playPlansUnavailable,
  };

  Future<void> _loadProducts() async {
    if (!mounted) return;
    setState(() {
      _productsLoading = true;
      _productProblem = null;
    });
    try {
      final products = await (widget.loadProducts ?? _billing.products)();
      if (!mounted) return;
      setState(() {
        _products = products;
        _productProblem = products.isEmpty
            ? PlayProductProblem.noEligiblePlans
            : null;
        if (!products.containsKey(_selectedId)) {
          if (products.containsKey(PlayBillingService.monthlyId)) {
            _selectedYearly = false;
          } else if (products.containsKey(PlayBillingService.yearlyId)) {
            _selectedYearly = true;
          }
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _products = {};
        _productProblem = error is PlayProductException
            ? error.problem
            : PlayProductProblem.queryFailed;
      });
    } finally {
      if (mounted) setState(() => _productsLoading = false);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        !_subscribed &&
        !_productsLoading &&
        !_products.containsKey(_selectedId)) {
      unawaited(_loadProducts());
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadState();
    _billingEvents = _billing.events.listen((event) async {
      if (!mounted) return;
      setState(() => _submitting = false);
      if (event.success) {
        await _loadState();
        if (mounted) {
          await _showSuccess();
        }
      } else {
        _showError(event.message);
      }
    });
    unawaited(_loadProducts());
    unawaited(_loadChoice());
  }

  Future<void> _loadChoice() async {
    final available = await _billing.choiceAvailable();
    if (mounted) setState(() => _choiceAvailable = available);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _billingEvents?.cancel();
    super.dispose();
  }

  /// "25 Nov 2026" for a windowed Pro grant. Null when Pro has no end date.
  String? get _proEndLabel {
    final raw = _proUntil;
    if (raw == null || raw.isEmpty) return null;
    final d = DateTime.tryParse(raw)?.toLocal();
    if (d == null) return null;
    return MaterialLocalizations.of(context).formatShortDate(d);
  }

  Future<void> _loadState() async {
    await SubscriptionService.instance.load();
    final prefs = await SharedPreferences.getInstance();
    final accountId = AccountPartition.activeFromPrefs(prefs);
    final subscribed = SubscriptionService.instance.isSubscribed;
    final date = SubscriptionService.instance.subscribedAt;
    final proUntil = SubscriptionService.instance.proUntil;
    final isAdmin = await SubscriptionService.instance.isAdmin();
    if (mounted) {
      setState(() {
        _phone = accountId.isEmpty ? null : accountId;
        _subscribed = subscribed;
        _subscribedDate = date;
        _proUntil = proUntil;
        _isAdmin = isAdmin;
      });
    }
    if (accountId.isNotEmpty && !subscribed) await _checkPaymentStatus();
    if (mounted) setState(() => _checking = false);
  }

  Future<void> _checkPaymentStatus() async {
    try {
      // Phase 2: no identifier in the URL â€” the token identifies the caller,
      // so the status returned is always this user's own.
      final res = await AuthHttp.get(
        Uri.parse('${GeminiService.serverUrl}/me/payment/status'),
      ).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map) {
          if (data['subscribed'] == true && !_subscribed) {
            // A restore, not a purchase: no celebration.
            await SubscriptionService.instance.verifyServerSubscription();
            if (mounted) {
              setState(() {
                _subscribed = SubscriptionService.instance.isSubscribed;
                _proUntil = SubscriptionService.instance.proUntil;
              });
            }
          }
        }
      }
    } catch (e, st) {
      logError('SubscriptionScreen._checkPaymentStatus', e, st);
    }
  }

  /// Full-screen celebration after a verified purchase. Awaited so the screen
  /// can refresh its Pro state once the user dismisses it.
  Future<void> _showSuccess() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => PaymentSuccessScreen(yearly: _selectedYearly),
      ),
    );
    if (mounted) {
      await SubscriptionService.instance.load();
      // Still mounted? The load awaits prefs and Firestore.
      if (!mounted) return;
      setState(() {
        _subscribed = SubscriptionService.instance.isSubscribed;
        _subscribedDate = SubscriptionService.instance.subscribedAt;
        _proUntil = SubscriptionService.instance.proUntil;
      });
    }
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          msg,
          style: const TextStyle(color: StitchTokens.onErrorContainer),
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: StitchTokens.errorContainer,
      ),
    );
  }

  Future<void> _buyWithPlay() async {
    final product =
        _products[_selectedYearly
            ? PlayBillingService.yearlyId
            : PlayBillingService.monthlyId];
    if (product == null) {
      await _loadProducts();
      if (mounted &&
          !_products.containsKey(
            _selectedYearly
                ? PlayBillingService.yearlyId
                : PlayBillingService.monthlyId,
          )) {
        _showError('This plan is unavailable in Google Play.');
      }
      return;
    }
    setState(() => _submitting = true);
    try {
      if (_choiceAvailable) {
        await _buyWithChoice();
        if (mounted) setState(() => _submitting = false);
        return;
      }
      if (!await _billing.buy(product) && mounted) {
        setState(() => _submitting = false);
        _showError('Could not open Google Play checkout.');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _submitting = false);
        _showError('Could not open Google Play checkout.');
      }
    }
  }

  Future<void> _buyWithChoice() async {
    final result = await _billing.launchChoice(_selectedId);
    if (!mounted) return;
    switch (result['status']) {
      case 'play':
        await _billing.verifyChoicePurchase(result['token'] as String);
        if (mounted) {
          await _loadState();
          if (mounted) await _showSuccess();
        }
      case 'alternative':
        final token = result['token'] as String;
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Razorpay'),
            content: Text(_selectedYearly
                ? 'MacroSnap Pro · ₹999/year'
                : 'MacroSnap Pro · ₹99/month'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: Text(_strings.cancel)),
              FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(_strings.continueLabel)),
            ],
          ),
        );
        if (confirmed != true || !mounted) return;
        final payment = await RazorpayService.purchase(
          name: 'MacroSnap User',
          yearly: _selectedYearly,
          externalTransactionToken: token,
        );
        if (!mounted) return;
        if (payment.outcome == PaymentOutcome.success) {
          await _loadState();
          if (mounted) await _showSuccess();
        } else if (payment.outcome != PaymentOutcome.cancelled) {
          _showError(payment.message ?? 'Payment could not be confirmed.');
        }
      case 'cancelled':
        return;
      case 'pending':
        _showError('Your payment is pending. Restore purchases to check it.');
      default:
        _showError('Could not open billing. Please try again.');
    }
  }

  Future<void> _restorePlay() async {
    try {
      await _billing.restore();
      if (mounted) _showError('Checking Google Play purchases.');
    } catch (_) {
      if (mounted) _showError('Could not restore Google Play purchases.');
    }
  }

  void _startLogin() async {
    final phone = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const PhoneLoginScreen()),
    );
    if (phone != null && mounted) {
      setState(() => _phone = phone);
      // This endpoint requires an authenticated user. Its initial request may
      // have run before login, so retry billing choices after login succeeds.
      unawaited(_loadChoice());
      unawaited(_loadProducts());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: StitchTokens.surface,
      appBar: AppBar(
        backgroundColor: StitchTokens.surface,
        centerTitle: true,
        leadingWidth: 60,
        leading: Padding(
          padding: const EdgeInsets.only(left: 20),
          child: IconButton(
            tooltip: appLabel(context, AppText.back),
            onPressed: () => Navigator.pop(context),
            style: IconButton.styleFrom(
              minimumSize: const Size(40, 40),
              maximumSize: const Size(40, 40),
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              backgroundColor: StitchTokens.surfaceContainer,
              foregroundColor: StitchTokens.onSurfaceVariant,
              shape: RoundedRectangleBorder(
                borderRadius: StitchTokens.borderMd,
              ),
            ),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
        ),
        title: const LocalizedText(
          AppText.uiMacroSnapProa3d4b3,
          style: StitchTokens.headlineMd,
        ),
        actions: const [SizedBox(width: 56)],
      ),
      bottomNavigationBar: _subscribed ? null : _buildCheckoutBar(context),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildOfferCard(context),
              const SizedBox(height: 16),
              const LocalizedText(
                AppText.uiEverythingInPro,
                style: StitchTokens.titleLg,
              ),
              const SizedBox(height: 8),
              _buildBenefitsCard(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOfferCard(BuildContext context) {
    final badge = _subscribed
        ? (_isAdmin ? 'LIFETIME PRO' : 'PRO ACTIVE')
        : appLabel(context, AppText.uiLabel81a99ae2146e);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: StitchTokens.cardDecoration(
        color: StitchTokens.surfaceContainer,
        borderRadius: StitchTokens.borderXl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OverflowBar(
            alignment: MainAxisAlignment.spaceBetween,
            overflowSpacing: 6,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: StitchTokens.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badge,
                  style: StitchTokens.labelSm.copyWith(
                    color: _subscribed
                        ? StitchTokens.success
                        : StitchTokens.emberOrange,
                  ),
                ),
              ),
              if (!_subscribed)
                LocalizedText(
                  AppText.cancelAnytime,
                  style: StitchTokens.monoSm.copyWith(
                    color: StitchTokens.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (_subscribed) ...[
            Text(
              _isAdmin ? 'Lifetime Pro access' : 'Your Pro is active',
              style: StitchTokens.displayLgMobile.copyWith(
                color: StitchTokens.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _isAdmin
                  ? appLabel(context, AppText.uiLabelf9d1b47223ef)
                  : _proEndLabel != null
                  ? 'Your Pro access is active through $_proEndLabel.'
                  : _subscribedDate != null
                  ? appLabel(context, AppText.uiLabel487c6132867e)
                  : appLabel(context, AppText.uiLabel99baa06a4554),
              style: StitchTokens.bodyMd.copyWith(
                color: StitchTokens.onSurfaceVariant,
              ),
            ),
          ] else ...[
            _buildPlanSelector(),
            const SizedBox(height: 18),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  _price(_selectedYearly),
                  style: StitchTokens.displayLgMobile.copyWith(
                    color: StitchTokens.emberOrange,
                  ),
                ),
                if (_products.containsKey(_selectedId))
                  Text(
                    _selectedYearly ? 'per year' : 'per month',
                    style: StitchTokens.titleMd.copyWith(
                      color: StitchTokens.onSurface,
                    ),
                  ),
              ],
            ),
            if (!_productsLoading && !_products.containsKey(_selectedId)) ...[
              const SizedBox(height: 8),
              Text(
                _productMessage,
                style: StitchTokens.bodyMd.copyWith(
                  color: StitchTokens.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 12),
            LocalizedPhrase(
              AppPhrase.uiPhrase2e46d8960f35,
              [ScanGate.dailyLimit.toString()],
              style: StitchTokens.bodyMd.copyWith(
                color: StitchTokens.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 18),
            _buildPaymentOptions(),
          ],
        ],
      ),
    );
  }

  Widget _buildPaymentOptions() {
    final planAvailable = _products.containsKey(_selectedId);
    final billingChoiceReady = planAvailable && _choiceAvailable;
    final availabilityMessage = !planAvailable
        ? _strings.billingPlanUnavailable
        : billingChoiceReady
        ? _strings.billingChoiceReady
        : _strings.billingChoiceSetupNeeded;

    Widget method({
      required IconData icon,
      required String label,
      required bool enabled,
    }) {
      return Expanded(
        child: Container(
          constraints: const BoxConstraints(minHeight: 58),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: StitchTokens.cardDecoration(
            color: StitchTokens.surfaceContainerHigh,
            borderRadius: StitchTokens.borderLg,
            border: Border.all(
              color: enabled
                  ? StitchTokens.emberOrange
                  : StitchTokens.outlineVariant,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: enabled
                    ? StitchTokens.emberOrange
                    : StitchTokens.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: StitchTokens.labelLg.copyWith(
                    color: enabled
                        ? StitchTokens.onSurface
                        : StitchTokens.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: StitchTokens.cardDecoration(
        color: StitchTokens.surfaceContainerLow,
        borderRadius: StitchTokens.borderLg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_strings.billingOptionsTitle, style: StitchTokens.titleMd),
          const SizedBox(height: 10),
          Row(
            children: [
              method(
                icon: Icons.play_circle_outline_rounded,
                label: 'Google Play',
                enabled: planAvailable,
              ),
              const SizedBox(width: 10),
              method(
                icon: Icons.account_balance_wallet_outlined,
                label: 'Razorpay',
                enabled: billingChoiceReady,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            availabilityMessage,
            style: StitchTokens.bodyMd.copyWith(
              color: StitchTokens.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlanSelector() {
    Widget option({required bool yearly}) {
      final selected = _selectedYearly == yearly;
      final price = _price(yearly);
      final period = yearly ? '/year' : '/month';
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          label: '${yearly ? 'Yearly' : 'Monthly'} plan, $price $period',
          child: InkWell(
            borderRadius: StitchTokens.borderXl,
            onTap: () {
              if (_selectedYearly == yearly) return;
              unawaited(Haptics.tap());
              setState(() => _selectedYearly = yearly);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.all(12),
              decoration: StitchTokens.cardDecoration(
                color: StitchTokens.cardSurface,
                borderRadius: StitchTokens.borderXl,
                border: Border.all(
                  color: selected
                      ? StitchTokens.emberOrange
                      : StitchTokens.outlineVariant,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    yearly ? 'YEARLY' : 'MONTHLY',
                    style: StitchTokens.labelSm.copyWith(
                      color: selected
                          ? StitchTokens.primary
                          : StitchTokens.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: price,
                          style: StitchTokens.titleMd.copyWith(
                            color: StitchTokens.onSurface,
                          ),
                        ),
                        TextSpan(
                          text:
                              _products.containsKey(
                                yearly
                                    ? PlayBillingService.yearlyId
                                    : PlayBillingService.monthlyId,
                              )
                              ? ' $period'
                              : '',
                          style: StitchTokens.bodyMd.copyWith(
                            color: selected
                                ? StitchTokens.primary
                                : StitchTokens.onSurface,
                          ),
                        ),
                      ],
                    ),
                    softWrap: true,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // Stitch's two-column grid stretches both options to the height of the
    // yearly card, which includes the savings caption. A plain Flutter Row
    // leaves each Expanded child at its own intrinsic height.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          option(yearly: false),
          const SizedBox(width: StitchTokens.gutterMd),
          option(yearly: true),
        ],
      ),
    );
  }

  Widget _buildBenefitsCard(BuildContext context) {
    // Keep these claims tied to entitlements the app actually enforces.
    // Photo and barcode scans share the ten-per-day server cap. StepLimit
    // removes the recorded-step cap for Pro; avoid describing that as
    // unlimited custom targets. The old
    // Free-plan comparison also advertised cloud backup and streak tracking,
    // which are available without Pro, plus weekly insights that did not exist.
    final benefits = <({IconData icon, Color color, String title, String detail})>[
      (
        icon: Icons.bolt_rounded,
        color: StitchTokens.emberOrange,
        title: appLabel(context, AppText.uiLabelb743932eb79d),
        detail: 'Photo and barcode scans share one daily allowance',
      ),
      (
        icon: Icons.auto_awesome_rounded,
        color: StitchTokens.primary,
        title: appLabel(context, AppText.uiLabel52c2241e1cf1),
        detail: 'Instant meal ideas tailored to your remaining macros',
      ),
      (
        icon: Icons.speed_rounded,
        color: StitchTokens.secondary,
        title: appLabel(context, AppText.uiLabel853f5b499b65),
        detail: 'Full body composition tracking and custom meal plans',
      ),
      (
        icon: Icons.directions_walk_rounded,
        color: StitchTokens.success,
        title: appLabel(context, AppText.uiLabelc9aa80d78edb),
        detail:
            'Create more habits and join private leagues with other MacroSnap users.',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < benefits.length; index++) ...[
          if (index > 0) const SizedBox(height: StitchTokens.gutterSm),
          Container(
            padding: const EdgeInsets.all(StitchTokens.gutterLg),
            decoration: StitchTokens.cardDecoration(
              color: StitchTokens.cardSurface,
              borderRadius: StitchTokens.borderXl,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: StitchTokens.surfaceContainerHigh,
                    borderRadius: StitchTokens.borderLg,
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    benefits[index].icon,
                    color: benefits[index].color,
                    size: 20,
                  ),
                ),
                const SizedBox(width: StitchTokens.gutterMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        benefits[index].title,
                        style: StitchTokens.titleMd.copyWith(
                          color: StitchTokens.onSurface,
                        ),
                      ),
                      const SizedBox(height: StitchTokens.gutterXs),
                      Text(
                        benefits[index].detail,
                        style: StitchTokens.bodyMd.copyWith(
                          color: StitchTokens.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCheckoutBar(BuildContext context) {
    final isBusy = _checking || _submitting || _productsLoading;
    final needsLogin = _phone == null;
    final planAvailable = _products.containsKey(_selectedId);
    final label = _checking
        ? 'Checking your plan'
        : _submitting
        ? 'Opening secure checkout'
        : _productsLoading
        ? _strings.playPriceLoading
        : !planAvailable
        ? _strings.playRetryPrices
        : needsLogin
        ? 'Log in to continue'
        : _choiceAvailable
        ? _strings.choosePaymentMethod
        : _selectedYearly
        ? appStrings(context).subscribeYearly(_price(_selectedYearly))
        : appStrings(context).subscribeMonthly(_price(_selectedYearly));

    final terms = _checking
        ? 'Checking your account'
        : needsLogin
        ? 'Sign in required · Secure checkout'
        : _choiceAvailable
        ? _strings.billingChoiceFooter
        : _selectedYearly
        ? appStrings(context).renewsYearly
        : appStrings(context).renewsMonthly;

    return Container(
      decoration: BoxDecoration(
        color: StitchTokens.surfaceContainerLowest,
        border: Border(top: BorderSide(color: StitchTokens.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(20, 12, 20, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: isBusy
                    ? null
                    : () {
                        unawaited(Haptics.light());
                        if (!planAvailable) {
                          unawaited(_loadProducts());
                        } else if (needsLogin) {
                          _startLogin();
                        } else {
                          _buyWithPlay();
                        }
                      },
                style: FilledButton.styleFrom(
                  backgroundColor: StitchTokens.primaryContainer,
                  foregroundColor: StitchTokens.onPrimaryContainer,
                  shape: const StadiumBorder(),
                  minimumSize: const Size.fromHeight(40),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  textStyle: StitchTokens.labelLg,
                ),
                child: isBusy
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: StitchTokens.onPrimaryContainer,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(label, textAlign: TextAlign.center),
                          ),
                        ],
                      )
                    : Text(label, textAlign: TextAlign.center),
              ),
            ),
            if (!needsLogin)
              TextButton(
                onPressed: isBusy ? null : _restorePlay,
                child: const LocalizedText(AppText.restorePurchases),
              ),
            const SizedBox(height: 4),
            Text(
              terms,
              textAlign: TextAlign.center,
              style: StitchTokens.labelSm.copyWith(
                color: StitchTokens.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
