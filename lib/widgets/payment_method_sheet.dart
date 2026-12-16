import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../ui/stitch/stitch_tokens.dart';

enum PaymentMethod { razorpay, googlePlay, retry }

/// Presents the plan and the methods that can actually be used for this account.
Future<PaymentMethod?> showPaymentMethodSheet(
  BuildContext context, {
  required String planName,
  required String renewal,
  required String playPrice,
  required String razorPrice,
  required bool playAvailable,
  required bool razorAvailable,
}) => showModalBottomSheet<PaymentMethod>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: StitchTokens.surfaceContainer,
  shape: StitchTokens.sheetShape,
  clipBehavior: Clip.antiAlias,
  builder: (_) => _PaymentMethodSheet(
    planName: planName,
    renewal: renewal,
    playPrice: playPrice,
    razorPrice: razorPrice,
    playAvailable: playAvailable,
    razorAvailable: razorAvailable,
  ),
);

class _PaymentMethodSheet extends StatefulWidget {
  const _PaymentMethodSheet({
    required this.planName,
    required this.renewal,
    required this.playPrice,
    required this.razorPrice,
    required this.playAvailable,
    required this.razorAvailable,
  });

  final String planName, renewal, playPrice, razorPrice;
  final bool playAvailable, razorAvailable;

  @override
  State<_PaymentMethodSheet> createState() => _PaymentMethodSheetState();
}

class _PaymentMethodSheetState extends State<_PaymentMethodSheet> {
  late PaymentMethod? selected = widget.razorAvailable
      ? PaymentMethod.razorpay
      : widget.playAvailable
      ? PaymentMethod.googlePlay
      : null;

  @override
  Widget build(BuildContext context) {
    final strings =
        AppLocalizations.of(context) ??
        lookupAppLocalizations(const Locale('en'));
    final price = selected == PaymentMethod.razorpay
        ? widget.razorPrice
        : widget.playPrice;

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
        enabled: available,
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
            onTap: available ? () => setState(() => selected = method) : null,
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
                        widget.planName,
                        style: StitchTokens.titleMd.copyWith(
                          color: StitchTokens.onSurface,
                        ),
                      ),
                      Text(
                        widget.renewal,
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
                : strings.billingChoiceSetupNeeded,
            widget.razorAvailable,
          ),
          const SizedBox(height: 8),
          option(
            PaymentMethod.googlePlay,
            Icons.shopping_bag_outlined,
            'Google Play Pay',
            widget.playAvailable
                ? strings.googlePlayPaymentDetails
                : strings.billingPlanUnavailable,
            widget.playAvailable,
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () =>
                Navigator.pop(context, selected ?? PaymentMethod.retry),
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
          if (selected == PaymentMethod.razorpay) ...[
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
