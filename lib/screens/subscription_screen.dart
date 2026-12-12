import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import '../services/auth_http.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../ui/stitch/stitch_tokens.dart';
import '../core/haptics.dart';
import 'phone_login_screen.dart';
import '../services/gemini_service.dart';
import '../services/razorpay_service.dart';
import '../services/currency_service.dart';
import '../services/subscription_service.dart';
import '../services/account_partition.dart';
import '../services/scan_gate.dart';
import 'payment_result_screen.dart';
import '../services/crash_reporting.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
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
  /// the admin's lifetime grant — neither has an end date to show.
  String? _proUntil;

  /// Prices on this screen are re-labelled in the buyer's own currency (see
  /// [CurrencyService]); Razorpay charges ₹99 monthly or ₹999 yearly.
  final CurrencyService _money = CurrencyService.instance;

  @override
  void initState() {
    super.initState();
    _loadState();
  }

  @override
  void dispose() {
    super.dispose();
  }

  /// "25 Nov 2026" for a windowed Pro grant. Null when Pro has no end date.
  String? get _proEndLabel {
    final raw = _proUntil;
    if (raw == null || raw.isEmpty) return null;
    final d = DateTime.tryParse(raw)?.toLocal();
    if (d == null) return null;
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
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
      // Phase 2: no identifier in the URL — the token identifies the caller,
      // so the status returned is always this user's own.
      final res = await AuthHttp.get(
        Uri.parse('${GeminiService.serverUrl}/me/payment/status'),
      ).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map) {
          if (data['subscribed'] == true && !_subscribed) {
            // A restore, not a purchase: no celebration.
            await _activateFromServer(announce: false);
          }
        }
      }
    } catch (e, st) {
      logError('SubscriptionScreen._checkPaymentStatus', e, st);
    }
  }

  /// Switches the screen to Pro and (unless [announce] is false) plays the
  /// full-screen celebration. [announce] is false when Pro was simply restored
  /// on opening the screen — that is not a purchase the user just made.
  Future<void> _activateFromServer({bool announce = true}) async {
    // Post-activation side effects (pro reminders + meal-store refresh) live
    // inside SubscriptionService.activate so they aren't duplicated here and
    // in RazorpayService.
    await SubscriptionService.instance.activate();
    final now =
        SubscriptionService.instance.subscribedAt ??
        DateTime.now().toIso8601String();
    if (!mounted) return;
    setState(() {
      _subscribed = true;
      _subscribedDate = now;
      _proUntil = SubscriptionService.instance.proUntil;
    });
    if (announce) await _showSuccess();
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

  /// Returns [PaymentAction.retry] when the user wants another attempt.
  Future<PaymentAction?> _showFailure(String message) {
    return Navigator.of(context).push<PaymentAction>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => PaymentFailureScreen(message: message),
      ),
    );
  }

  Future<void> _showPending(String message) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => PaymentPendingScreen(
          message: message,
          onCheckAgain: RazorpayService.refreshStatus,
        ),
      ),
    );
    if (mounted) {
      await SubscriptionService.instance.load();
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

  /// Paying happens inside the app: Razorpay's native sheet opens over this
  /// screen and the outcome comes back as one [PaymentResult], so the user is
  /// never bounced into a browser mid-purchase.
  Future<void> _payWithRazorpay() async {
    if (_phone == null) return;
    setState(() => _submitting = true);
    PaymentResult result;
    try {
      // Identity (phone/email) comes from the verified token on the server.
      result = await RazorpayService.purchase(
        name: 'MacroSnap User',
        yearly: _selectedYearly,
      );
    } catch (e) {
      result = PaymentResult.failed('Could not start the payment: $e');
    }
    if (!mounted) return;
    setState(() => _submitting = false);

    switch (result.outcome) {
      case PaymentOutcome.success:
        await _activateFromServer();
        break;
      case PaymentOutcome.cancelled:
        _showError('Payment cancelled');
        break;
      case PaymentOutcome.pending:
        await _showPending(
          result.message ?? 'Confirming your payment with the bank.',
        );
        break;
      case PaymentOutcome.failed:
        final action = await _showFailure(
          result.message ?? 'The payment did not go through.',
        );
        if (action == PaymentAction.retry && mounted) await _payWithRazorpay();
        break;
    }
  }

  void _startLogin() async {
    final phone = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const PhoneLoginScreen()),
    );
    if (phone != null && mounted) setState(() => _phone = phone);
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
            tooltip: 'Back',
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
        title: const Text(
          'MacroSnap Pro',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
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
              if (!_subscribed &&
                  _money.chargeNoteFor(
                        _selectedYearly
                            ? CurrencyService.proYearlyInr
                            : CurrencyService.proMonthlyInr,
                      ) !=
                      null) ...[
                const SizedBox(height: 8),
                Text(
                  _money.chargeNoteFor(
                    _selectedYearly
                        ? CurrencyService.proYearlyInr
                        : CurrencyService.proMonthlyInr,
                  )!,
                  textAlign: TextAlign.center,
                  style: StitchTokens.labelSm.copyWith(
                    color: StitchTokens.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              const Text('Everything in Pro', style: StitchTokens.titleLg),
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
        : 'PRO MEMBERSHIP';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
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
                Text(
                  _selectedYearly
                      ? 'Save ${_money.format(CurrencyService.proMonthlyInr * 12 - CurrencyService.proYearlyInr)}/yr'
                      : 'Cancel anytime',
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
                  ? 'All Pro features, free forever.'
                  : _proEndLabel != null
                  ? 'Your Pro access is active through $_proEndLabel.'
                  : _subscribedDate != null
                  ? 'Your subscription is active and renews on its selected plan.'
                  : 'Enjoy all Pro features.',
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
                  _selectedYearly ? _money.yearlyLabel : _money.monthlyLabel,
                  style: StitchTokens.displayLgMobile.copyWith(
                    color: StitchTokens.emberOrange,
                  ),
                ),
                Text(
                  _selectedYearly ? 'per year' : 'per month',
                  style: StitchTokens.titleMd.copyWith(
                    color: StitchTokens.onSurface,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Get up to ${ScanGate.dailyLimit} AI meal and barcode scans each day, Guru nutrition coaching, and health tracking. Cancel anytime.',
              style: StitchTokens.bodyMd.copyWith(
                color: StitchTokens.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPlanSelector() {
    Widget option({required bool yearly}) {
      final selected = _selectedYearly == yearly;
      final price = yearly ? _money.yearlyLabel : _money.monthlyLabel;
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
              decoration: BoxDecoration(
                color: selected
                    ? StitchTokens.primaryContainer
                    : StitchTokens.surfaceContainerLow,
                borderRadius: StitchTokens.borderXl,
                border: Border.all(
                  color: selected
                      ? StitchTokens.primaryContainer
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
                          ? StitchTokens.onPrimaryContainer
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
                            color: selected
                                ? StitchTokens.onPrimaryContainer
                                : StitchTokens.onSurface,
                          ),
                        ),
                        TextSpan(
                          text: ' $period',
                          style: StitchTokens.bodyMd.copyWith(
                            color: selected
                                ? StitchTokens.onPrimaryContainer
                                : StitchTokens.onSurface,
                          ),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (yearly) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Save ${_money.format(CurrencyService.proMonthlyInr * 12 - CurrencyService.proYearlyInr)} yearly',
                      style: StitchTokens.labelSm.copyWith(
                        color: selected
                            ? StitchTokens.onPrimaryContainer
                            : StitchTokens.success,
                      ),
                    ),
                  ],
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
        title: '10 meal and barcode scans daily',
        detail: 'Photo and barcode scans share one daily allowance',
      ),
      (
        icon: Icons.auto_awesome_rounded,
        color: StitchTokens.primary,
        title: 'Guru nutrition AI',
        detail: 'Instant meal ideas tailored to your remaining macros',
      ),
      (
        icon: Icons.speed_rounded,
        color: StitchTokens.secondary,
        title: 'BMI calculator & AI diet plans',
        detail: 'Full body composition tracking and custom meal plans',
      ),
      (
        icon: Icons.directions_walk_rounded,
        color: StitchTokens.success,
        title: 'Unlimited habits & private leagues',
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
            decoration: BoxDecoration(
              color: StitchTokens.surfaceContainerLow,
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
    final isBusy = _checking || _submitting;
    final needsLogin = _phone == null;
    final label = _checking
        ? 'Checking your plan'
        : _submitting
        ? 'Opening secure checkout'
        : needsLogin
        ? 'Log in to continue'
        : 'Subscribe for ${_selectedYearly ? _money.yearlyLabel : _money.monthlyLabel}/${_selectedYearly ? 'year' : 'month'}';

    final terms = _checking
        ? 'Checking your account'
        : needsLogin
        ? 'Sign in required · Secure checkout by Razorpay'
        : 'Renews ${_selectedYearly ? 'yearly' : 'monthly'} · Secured by Razorpay · Cancel anytime';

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
                        if (needsLogin) {
                          _startLogin();
                        } else {
                          _payWithRazorpay();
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
