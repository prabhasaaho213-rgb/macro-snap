import '../widgets/localized_phrase.dart';
import '../widgets/localized_text.dart';
import '../widgets/glow_subscribe_slider.dart';
import '../l10n/app_localizations.dart';

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../data/subscription_api_repository.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../ui/stitch/stitch_tokens.dart';
import 'phone_login_screen.dart';
import '../services/billing_distribution.dart';
import '../services/play_billing_service.dart';

import '../services/subscription_service.dart';
import '../services/account_partition.dart';
import '../services/scan_gate.dart';
import 'payment_result_screen.dart' show PaymentSuccessScreen;
import '../services/crash_reporting.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({
    super.key,
    this.repository = const BackendSubscriptionApiRepository(),
    this.checkoutSupported,
    this.loadPlayProducts,
    this.playEvents,
  });

  final SubscriptionApiRepository repository;
  final Future<Map<String, ProductDetails>> Function()? loadPlayProducts;
  final Stream<PlayBillingEvent>? playEvents;

  /// Allows tests to exercise both supported and unsupported platforms.
  final bool? checkoutSupported;

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen>
    with WidgetsBindingObserver {
  bool get _playSupported =>
      widget.checkoutSupported ?? BillingDistribution.playBillingSupported;
  String? _phone;
  Map<String, ProductDetails> _playProducts = {};
  bool _playLoading = false;
  StreamSubscription<PlayBillingEvent>? _playEvents;
  String get _selectedPlayId => _selectedYearly
      ? PlayBillingService.yearlyId
      : PlayBillingService.monthlyId;
  String? get _playPrice => _playProducts[_selectedPlayId]?.price;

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

  AppLocalizations get _strings =>
      AppLocalizations.of(context) ??
      lookupAppLocalizations(const Locale('en'));

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || _checking || _submitting) return;
    // A hosted payment can finish while the app is in the background.
    unawaited(_loadState());
    if (_playSupported && _playProducts.isEmpty) {
      unawaited(_loadPlayProducts());
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadState();
    if (_playSupported) {
      _playEvents = (widget.playEvents ?? PlayBillingService.instance.events)
          .listen((event) {
            if (!mounted) return;
            if (event.success) {
              unawaited(_finishPlayPurchase());
            } else {
              _showError(event.message);
            }
          });
      unawaited(_loadPlayProducts());
    }
  }

  Future<void> _loadPlayProducts() async {
    if (_playLoading) return;
    setState(() => _playLoading = true);
    try {
      final products =
          await (widget.loadPlayProducts?.call() ??
              PlayBillingService.instance.products());
      if (!mounted) return;
      setState(() {
        _playProducts = products;
        if (!products.containsKey(_selectedPlayId)) {
          _selectedYearly = !products.containsKey(PlayBillingService.monthlyId);
        }
      });
    } catch (error, stackTrace) {
      logError('SubscriptionScreen._loadPlayProducts', error, stackTrace);
      if (mounted) setState(() => _playProducts = {});
    } finally {
      if (mounted) setState(() => _playLoading = false);
    }
  }

  Future<void> _finishPlayPurchase() async {
    await _loadState();
    if (mounted && _subscribed) await _showSuccess();
  }

  Future<void> _buyPlay() async {
    final product = _playProducts[_selectedPlayId];
    if (product == null) return;
    setState(() => _submitting = true);
    try {
      final launched = await PlayBillingService.instance.buy(product);
      if (!launched && mounted) {
        _showError('Google Play checkout could not open. Please retry.');
      }
    } catch (error, stackTrace) {
      logError('SubscriptionScreen._buyPlay', error, stackTrace);
      if (mounted) {
        _showError('Google Play checkout could not open. Please retry.');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _restorePlay() async {
    setState(() => _submitting = true);
    try {
      await PlayBillingService.instance.restore();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Checking Google Play purchases…')),
        );
      }
    } catch (error, stackTrace) {
      logError('SubscriptionScreen._restorePlay', error, stackTrace);
      if (mounted) {
        _showError('Could not restore Google Play purchases. Please retry.');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_playEvents?.cancel());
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
    try {
      await SubscriptionService.instance.load();
      final prefs = await SharedPreferences.getInstance();
      final accountId = AccountPartition.activeFromPrefs(prefs);
      final subscribed = SubscriptionService.instance.isSubscribed;
      final date = SubscriptionService.instance.subscribedAt;
      final proUntil = SubscriptionService.instance.proUntil;
      final isAdmin = await SubscriptionService.instance.isAdmin();
      if (!mounted) return;
      setState(() {
        _phone = accountId.isEmpty ? null : accountId;
        _subscribed = subscribed;
        _subscribedDate = date;
        _proUntil = proUntil;
        _isAdmin = isAdmin;
      });
      if (accountId.isNotEmpty && !subscribed) await _checkPaymentStatus();
    } catch (error, stackTrace) {
      logError('SubscriptionScreen._loadState', error, stackTrace);
      if (mounted) _showError('Could not refresh your plan. Please try again.');
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _checkPaymentStatus() async {
    try {
      // Phase 2: no identifier in the URL â€” the token identifies the caller,
      // so the status returned is always this user's own.
      final res = await widget.repository.paymentStatus();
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

  void _startLogin() async {
    final phone = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const PhoneLoginScreen()),
    );
    if (phone != null && mounted) {
      setState(() => _phone = phone);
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
            if (!_isAdmin && _subscribedDate?.startsWith('1900') != true)
              TextButton.icon(
                onPressed: () async {
                  final uri = Uri.parse(
                    'https://play.google.com/store/account/subscriptions?package=com.macrosnap.macro_snap',
                  );
                  var opened = false;
                  try {
                    opened = await launchUrl(
                      uri,
                      mode: LaunchMode.externalApplication,
                    );
                  } catch (e, st) {
                    logError('SubscriptionScreen.manageSubscription', e, st);
                  }
                  if (!opened && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Could not open Google Play subscriptions.',
                        ),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.manage_accounts_outlined),
                label: const Text('Manage Google Play subscription'),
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
                  _playPrice ?? _strings.playPriceUnavailable,
                  style: StitchTokens.displayLgMobile.copyWith(
                    color: StitchTokens.emberOrange,
                  ),
                ),
                Text(
                  _playSupported && _selectedYearly ? 'per year' : 'per month',
                  style: StitchTokens.titleMd.copyWith(
                    color: StitchTokens.onSurface,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            LocalizedPhrase(
              AppPhrase.uiPhrase2e46d8960f35,
              [ScanGate.dailyLimit.toString()],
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
      final id = yearly
          ? PlayBillingService.yearlyId
          : PlayBillingService.monthlyId;
      final price =
          _playProducts[id]?.price ??
          (_playLoading ? 'Loading…' : 'Unavailable');
      final selected = _playSupported && _selectedYearly == yearly;
      final period = yearly ? '/year' : '/month';
      return Expanded(
        child: Semantics(
          button: _playSupported,
          selected: selected,
          label: '${yearly ? 'Yearly' : 'Monthly'} plan, $price $period',
          child: InkWell(
            borderRadius: StitchTokens.borderXl,
            onTap: _playSupported && _playProducts.containsKey(id)
                ? () => setState(() => _selectedYearly = yearly)
                : null,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.all(12),
              decoration: StitchTokens.cardDecoration(
                color: selected
                    ? StitchTokens.surfaceContainerHigh
                    : StitchTokens.cardSurface,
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
                      color: StitchTokens.onSurfaceVariant,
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
                          text: ' $period',
                          style: StitchTokens.bodyMd.copyWith(
                            color: StitchTokens.onSurface,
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
    // Photo scans, rechecks and typed estimates share the daily cap. StepLimit
    // removes the recorded-step cap for Pro; avoid describing that as
    // unlimited custom targets. The old
    // Free-plan comparison also advertised cloud backup and streak tracking,
    // which are available without Pro, plus weekly insights that did not exist.
    final benefits = <({IconData icon, Color color, String title, String detail})>[
      (
        icon: Icons.bolt_rounded,
        color: StitchTokens.emberOrange,
        title: appLabel(context, AppText.uiLabelb743932eb79d),
        detail:
            'Photo scans, rechecks and typed AI estimates share the daily allowance. Barcode lookups are separate.',
      ),
      (
        icon: Icons.auto_awesome_rounded,
        color: StitchTokens.primary,
        title: appLabel(context, AppText.uiLabel52c2241e1cf1),
        detail:
            'Up to 3 Guru chats per day, tailored to your remaining macros.',
      ),
      (
        icon: Icons.speed_rounded,
        color: StitchTokens.secondary,
        title: appLabel(context, AppText.uiLabel853f5b499b65),
        detail:
            'Body composition tracking and up to 4 AI diet plans per month.',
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

  Widget _buildPlayCheckoutBar(BuildContext context) {
    final needsLogin = _phone == null;
    final busy = _checking || _submitting || _playLoading;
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
              child: !busy && !needsLogin && _playPrice != null
                  ? GlowSubscribeSlider(
                      label: _strings.slideToSubscribe,
                      onConfirm: () => unawaited(_buyPlay()),
                    )
                  : FilledButton(
                      onPressed: busy
                          ? null
                          : () {
                              if (needsLogin) {
                                _startLogin();
                              } else if (_playPrice == null) {
                                unawaited(_loadPlayProducts());
                              } else {
                                unawaited(_buyPlay());
                              }
                            },
                      child: Text(
                        busy
                            ? _strings.billingCheckingPlay
                            : needsLogin
                            ? _strings.billingLoginContinue
                            : _playPrice == null
                            ? _strings.billingRetryPlay
                            : _strings.billingSubscribePlay,
                      ),
                    ),
            ),
            TextButton(
              onPressed: busy || needsLogin
                  ? null
                  : () => unawaited(_restorePlay()),
              child: Text(_strings.billingRestore),
            ),
            Text(
              'Google Play · ${_strings.cancelAnytime}',
              style: StitchTokens.labelSm.copyWith(
                color: StitchTokens.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCheckoutBar(BuildContext context) {
    if (_playSupported) return _buildPlayCheckoutBar(context);
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.all(20),
      child: Text(
        'Purchases are unavailable in this build.',
        textAlign: TextAlign.center,
        style: StitchTokens.bodyMd.copyWith(
          color: StitchTokens.onSurfaceVariant,
        ),
      ),
    );
  }
}
