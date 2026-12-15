import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../widgets/localized_text.dart';

/// Requests are reviewed by the support team. Opening a mail draft does not
/// submit a request or confirm that an opt-out has been processed.
class PrivacyRequestScreen extends StatefulWidget {
  const PrivacyRequestScreen({super.key});

  static const email = 'macrosnap7@gmail.com';
  static const reasons = [
    'Request access', 'Request correction', 'Request deletion',
    'Opt out of sale or sharing', 'Limit use of sensitive data',
    'Request data portability', 'Request restriction',
  ];

  static const labels = <String, AppText>{
    'Request access': AppText.uiRequestAccess,
    'Request correction': AppText.uiRequestCorrection,
    'Request deletion': AppText.uiRequestDeletion,
    'Opt out of sale or sharing': AppText.uiOptOutOfSaleOrSharing,
    'Limit use of sensitive data': AppText.uiLimitUseOfSensitiveData,
    'Request data portability': AppText.uiRequestDataPortability,
    'Request restriction': AppText.uiRequestRestriction,
  };

  static Uri requestUri(String reason) => Uri(
    scheme: 'mailto',
    path: email,
    query: 'subject=${Uri.encodeComponent('MacroSnap privacy request: $reason')}'
        '&body=${Uri.encodeComponent('I would like to submit this privacy request: $reason.')}',
  );

  @override
  State<PrivacyRequestScreen> createState() => _PrivacyRequestScreenState();
}

class _PrivacyRequestScreenState extends State<PrivacyRequestScreen> {
  String? _reason;

  Future<void> _openEmail() async {
    final reason = _reason;
    if (reason == null) return;
    bool opened = false;
    try {
      opened = await launchUrl(PrivacyRequestScreen.requestUri(reason),
          mode: LaunchMode.externalApplication);
    } catch (_) {
      // The copy action remains available when there is no mail handler.
    }
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: LocalizedText(AppText.uiEmailAppUnavailableYouCanCopyTheAddressInstead),
      ));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const LocalizedText(AppText.privacyRequests)),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      const LocalizedText(AppText.uiChooseARequestToPrepareAnEmailToOurPrivacyContactYouCanAlsoEmailUsDirectlyWithoutSigningIn),
      const SizedBox(height: 20),
      DropdownButtonFormField<String>(
        decoration: const InputDecoration(label: LocalizedText(AppText.uiChooseARequest)),
        initialValue: _reason,
        items: [
          for (final reason in PrivacyRequestScreen.reasons)
            DropdownMenuItem(value: reason, child: LocalizedText(PrivacyRequestScreen.labels[reason]!)),
        ],
        onChanged: (value) => setState(() => _reason = value),
      ),
      const SizedBox(height: 16),
      FilledButton(onPressed: _reason == null ? null : _openEmail,
          child: const LocalizedText(AppText.uiOpenEmailApp)),
      TextButton(onPressed: () async {
        await Clipboard.setData(const ClipboardData(text: PrivacyRequestScreen.email));
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text(PrivacyRequestScreen.email)));
        }
      }, child: const LocalizedText(AppText.uiCopyEmailAddress)),
      const SelectableText(PrivacyRequestScreen.email),
    ]),
  );
}
