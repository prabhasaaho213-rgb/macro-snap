import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../ui/stitch/stitch_tokens.dart';

enum PaymentMethod { razorpay, googlePlay, retry }

class PaymentSelection {
  const PaymentSelection(this.method, this.yearly);
  final PaymentMethod method;
  final bool yearly;
}

/// Presents the plan and the methods that can actually be used for this account.
Future<PaymentSelection?> showPaymentMethodSheet(
  BuildContext context, {
  required String monthlyPlayPrice,
  required String yearlyPlayPrice,
  required bool monthlyPlayAvailable,
  required bool yearlyPlayAvailable,
  required bool monthlyRazorAvailable,
  required bool yearlyRazorAvailable,
  required String unavailableReason,
  String? razorUnavailableReason,
  bool showPaymentChoiceNotice = true,
}) => showModalBottomSheet<PaymentSelection>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: StitchTokens.surfaceContainer,
  shape: StitchTokens.sheetShape,
  clipBehavior: Clip.antiAlias,
  builder: (_) => _PaymentMethodSheet(
    monthlyPlayPrice: monthlyPlayPrice,
    yearlyPlayPrice: yearlyPlayPrice,
    monthlyPlayAvailable: monthlyPlayAvailable,
    yearlyPlayAvailable: yearlyPlayAvailable,
    monthlyRazorAvailable: monthlyRazorAvailable,
    yearlyRazorAvailable: yearlyRazorAvailable,
    unavailableReason: unavailableReason,
    razorUnavailableReason: razorUnavailableReason,
    showPaymentChoiceNotice: showPaymentChoiceNotice,
  ),
);

class _PaymentMethodSheet extends StatefulWidget {
  const _PaymentMethodSheet({
    required this.monthlyPlayPrice,
    required this.yearlyPlayPrice,
    required this.monthlyPlayAvailable,
    required this.yearlyPlayAvailable,
    required this.monthlyRazorAvailable,
    required this.yearlyRazorAvailable,
    required this.unavailableReason,
    this.razorUnavailableReason,
    required this.showPaymentChoiceNotice,
  });

  final String monthlyPlayPrice, yearlyPlayPrice;
  final bool monthlyPlayAvailable, yearlyPlayAvailable;
  final bool monthlyRazorAvailable, yearlyRazorAvailable;
  final String unavailableReason;
  final String? razorUnavailableReason;
  final bool showPaymentChoiceNotice;

  @override
  State<_PaymentMethodSheet> createState() => _PaymentMethodSheetState();
}

class _PaymentMethodSheetState extends State<_PaymentMethodSheet> {
  bool yearly = false;
  bool get razorAvailable =>
      yearly ? widget.yearlyRazorAvailable : widget.monthlyRazorAvailable;
  bool get playAvailable =>
      yearly ? widget.yearlyPlayAvailable : widget.monthlyPlayAvailable;
  late PaymentMethod? selected = widget.monthlyRazorAvailable
      ? PaymentMethod.razorpay
      : widget.monthlyPlayAvailable
      ? PaymentMethod.googlePlay
      : null;

  @override
  Widget build(BuildContext context) {
    final strings =
        AppLocalizations.of(context) ??
        lookupAppLocalizations(const Locale('en'));
    final price = selected == PaymentMethod.googlePlay
        ? (yearly ? widget.yearlyPlayPrice : widget.monthlyPlayPrice)
        : (yearly ? '₹999' : '₹99');

    Widget option(
      PaymentMethod method,
      IconData icon,
      String title,
      String description,
      bool available,
    ) {
      final active = selected == method;
      return Semantics(
        checked: active,
        enabled: true,
        hint: available ? null : description,
        inMutuallyExclusiveGroup: true,
        child: Material(
          color: active
              ? StitchTokens.surfaceContainerHigh
              : StitchTokens.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: StitchTokens.borderXl,
            side: BorderSide(
              color: active
                  ? StitchTokens.primary
                  : StitchTokens.outlineVariant,
              width: active ? 2 : 1,
            ),
          ),
          child: InkWell(
            borderRadius: StitchTokens.borderXl,
            onTap: () {
              if (available) {
                Navigator.pop(context, PaymentSelection(method, yearly));
                return;
              }
              final messenger = ScaffoldMessenger.of(context);
              messenger.hideCurrentSnackBar();
              messenger.showSnackBar(SnackBar(content: Text(description)));
            },
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: active
                          ? StitchTokens.primaryContainer
                          : StitchTokens.surfaceContainerHigh,
                      borderRadius: StitchTokens.borderLg,
                    ),
                    child: Icon(
                      icon,
                      color: active
                          ? StitchTokens.onPrimaryContainer
                          : StitchTokens.secondary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: StitchTokens.titleMd.copyWith(
                            color: StitchTokens.onSurface,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          description,
                          style: StitchTokens.bodyMd.copyWith(
                            color: StitchTokens.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    active
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    color: active
                        ? StitchTokens.primary
                        : StitchTokens.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        24,
        12,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: const BoxDecoration(
                color: StitchTokens.outlineVariant,
                borderRadius: BorderRadius.all(Radius.circular(99)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'MacroSnap Pro',
                      style: StitchTokens.labelSm.copyWith(
                        color: StitchTokens.emberOrange,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      strings.choosePaymentMethod,
                      style: StitchTokens.headlineMd.copyWith(
                        color: StitchTokens.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
                color: StitchTokens.onSurfaceVariant,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              for (final periodIsYearly in [false, true])
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: periodIsYearly ? 0 : 8),
                    child: OutlinedButton(
                      onPressed: () => setState(() {
                        yearly = periodIsYearly;
                        if (selected == PaymentMethod.googlePlay &&
                            !playAvailable) {
                          selected = razorAvailable
                              ? PaymentMethod.razorpay
                              : null;
                        } else if (selected == PaymentMethod.razorpay &&
                            !razorAvailable) {
                          selected = playAvailable
                              ? PaymentMethod.googlePlay
                              : null;
                        } else if (selected == null && playAvailable) {
                          selected = PaymentMethod.googlePlay;
                        }
                      }),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: StitchTokens.onSurface,
                        side: BorderSide(
                          color: yearly == periodIsYearly
                              ? StitchTokens.primary
                              : StitchTokens.outlineVariant,
                        ),
                      ),
                      child: Text(
                        periodIsYearly
                            ? strings.yearlyPlan
                            : strings.monthlyPlan,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: StitchTokens.surfaceContainerLow,
              borderRadius: StitchTokens.borderXl,
              border: Border.all(color: StitchTokens.outlineVariant),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.workspace_premium,
                  color: StitchTokens.emberOrange,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        yearly ? strings.yearlyPlan : strings.monthlyPlan,
                        style: StitchTokens.titleMd.copyWith(
                          color: StitchTokens.onSurface,
                        ),
                      ),
                      Text(
                        yearly
                            ? strings.paymentRenewsYearly
                            : strings.paymentRenewsMonthly,
                        style: StitchTokens.bodyMd.copyWith(
                          color: StitchTokens.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    price,
                    textAlign: TextAlign.end,
                    style: StitchTokens.monoLg.copyWith(
                      color: StitchTokens.emberOrange,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          option(
            PaymentMethod.razorpay,
            Icons.bolt,
            'Razorpay',
            razorAvailable
                ? strings.razorpayPaymentDetails
                : (widget.razorUnavailableReason ??
                      strings.billingChoiceSetupNeeded),
            razorAvailable,
          ),
          const SizedBox(height: 8),
          option(
            PaymentMethod.googlePlay,
            Icons.shopping_bag_outlined,
            'Google Play Pay',
            playAvailable
                ? strings.googlePlayPaymentDetails
                : strings.billingPlanUnavailable,
            playAvailable,
          ),
          if (!playAvailable && !razorAvailable) ...[
            const SizedBox(height: 12),
            Text(
              widget.unavailableReason,
              style: StitchTokens.bodyMd.copyWith(
                color: StitchTokens.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => Navigator.pop(
              context,
              PaymentSelection(selected ?? PaymentMethod.retry, yearly),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: StitchTokens.primaryContainer,
              foregroundColor: StitchTokens.onPrimaryContainer,
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            ),
            icon: Icon(selected == null ? Icons.refresh : Icons.arrow_forward),
            label: Text(
              selected == null
                  ? strings.retryPaymentMethods
                  : '${strings.continueLabel} · ${selected == PaymentMethod.razorpay ? 'Razorpay' : 'Google Play Pay'}',
            ),
          ),
          if (selected == PaymentMethod.razorpay &&
              widget.showPaymentChoiceNotice) ...[
            const SizedBox(height: 8),
            Text(
              strings.paymentChoiceNotice,
              textAlign: TextAlign.center,
              style: StitchTokens.labelSm.copyWith(
                color: StitchTokens.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.lock_outline,
                size: 14,
                color: StitchTokens.onSurfaceVariant,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  strings.billingChoiceFooter,
                  textAlign: TextAlign.center,
                  style: StitchTokens.labelSm.copyWith(
                    color: StitchTokens.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
