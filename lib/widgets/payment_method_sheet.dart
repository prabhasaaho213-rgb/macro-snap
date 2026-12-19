import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../ui/stitch/stitch_tokens.dart';

enum PaymentMethod { razorpay, retry }

class PaymentSelection {
  const PaymentSelection(this.method, this.yearly);
  final PaymentMethod method;
  final bool yearly;
}

/// Chooses a Razorpay plan for the separately distributed GitHub APK.
Future<PaymentSelection?> showPaymentMethodSheet(
  BuildContext context, {
  required bool razorAvailable,
  required String unavailableReason,
}) => showModalBottomSheet<PaymentSelection>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: StitchTokens.surfaceContainer,
  shape: StitchTokens.sheetShape,
  clipBehavior: Clip.antiAlias,
  builder: (_) => _PaymentMethodSheet(
    razorAvailable: razorAvailable,
    unavailableReason: unavailableReason,
  ),
);

class _PaymentMethodSheet extends StatefulWidget {
  const _PaymentMethodSheet({
    required this.razorAvailable,
    required this.unavailableReason,
  });

  final bool razorAvailable;
  final String unavailableReason;

  @override
  State<_PaymentMethodSheet> createState() => _PaymentMethodSheetState();
}

class _PaymentMethodSheetState extends State<_PaymentMethodSheet> {
  bool yearly = false;
  late PaymentMethod? selected = widget.razorAvailable
      ? PaymentMethod.razorpay
      : null;

  @override
  Widget build(BuildContext context) {
    final strings =
        AppLocalizations.of(context) ??
        lookupAppLocalizations(const Locale('en'));
    final price = yearly ? '₹999' : '₹99';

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
                      strings.subscribeLabel,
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
                      onPressed: () => setState(() => yearly = periodIsYearly),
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
            widget.razorAvailable
                ? strings.razorpayPaymentDetails
                : widget.unavailableReason,
            widget.razorAvailable,
          ),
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
                  ? strings.tryAgain
                  : '${strings.continueLabel} · Razorpay',
            ),
          ),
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
                  'Razorpay · ${strings.cancelAnytime}',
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
