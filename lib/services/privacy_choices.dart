import '../screens/privacy_request_screen.dart';
import 'account_export_service.dart';
import '../widgets/localized_text.dart';
import '../l10n/app_localizations.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PrivacyChoices {
  @visibleForTesting
  static bool? consentOverride;
  static String? get _key {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      return uid == null ? null : 'gemini_consent_v1_$uid';
    } catch (_) { return null; }
  }

  static Future<bool> allowed() async {
    if (consentOverride != null) return consentOverride!;
    final key = _key;
    if (key == null) return false;
    return (await SharedPreferences.getInstance()).getBool(key) == true;
  }

  static Future<void> setAllowed(bool value) async {
    final key = _key;
    if (key != null) await (await SharedPreferences.getInstance()).setBool(key, value);
  }

  static Future<bool> assistantAllowed() async {
    if (consentOverride != null) return consentOverride!;
    final key = _key;
    if (key == null) return false;
    return (await SharedPreferences.getInstance()).getBool('assistant_$key') == true;
  }

  static Future<void> setAssistantAllowed(bool value) async {
    final key = _key;
    if (key != null) await (await SharedPreferences.getInstance()).setBool('assistant_$key', value);
  }

  static Future<bool> ensureAssistantConsent(BuildContext context) async {
    if (await assistantAllowed()) return true;
    if (!context.mounted) return false;
    final accepted = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const LocalizedText(AppText.aiCoachingAndMealPlans),
      content: const LocalizedText(AppText.guruAndAiMealPlansSendYourMessagesAndRelevantNutritionActivityAndProfileDetailsThroughMacrosnapToGoogleGeminiYouCanDeclineOrChangeThisChoiceInSettingsPrivacyChoices),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const LocalizedText(AppText.decline)),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const LocalizedText(AppText.allowAiProcessing)),
      ],
    ));
    if (accepted == true) await setAssistantAllowed(true);
    return accepted == true;
  }

  static Future<bool> ensureAiConsent(BuildContext context) async {
    if (await allowed()) return true;
    if (!context.mounted) return false;
    final accepted = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const LocalizedText(AppText.aiNutritionProcessing),
      content: const LocalizedText(AppText.toEstimateNutritionMacrosnapSendsTheMealPhotoOrDescriptionToItsServerAndGoogleGeminiYouCanDeclineAndLogNutritionManuallyChangeThisChoiceInSettingsPrivacyChoices),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const LocalizedText(AppText.decline)),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const LocalizedText(AppText.allowAiProcessing)),
      ],
    ));
    if (accepted == true) await setAllowed(true);
    return accepted == true;
  }
}

class PrivacyChoicesScreen extends StatefulWidget {
  const PrivacyChoicesScreen({super.key});
  @override
  State<PrivacyChoicesScreen> createState() => _PrivacyChoicesScreenState();
}

class _PrivacyChoicesScreenState extends State<PrivacyChoicesScreen> {
  bool? _allowed;
  bool? _assistantAllowed;
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    final allowed = await PrivacyChoices.allowed();
    final assistant = await PrivacyChoices.assistantAllowed();
    if (mounted) setState(() { _allowed = allowed; _assistantAllowed = assistant; });
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const LocalizedText(AppText.consent)),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).privacyChoicesIntro),
      SwitchListTile(title: const LocalizedText(AppText.allowAiNutritionProcessing),
        subtitle: const LocalizedText(AppText.sendMealPhotosOrDescriptionsToGoogleGeminiForEstimates),
        value: _allowed ?? false, onChanged: _allowed == null ? null : (v) async {
          if (v) {
            if (!await PrivacyChoices.ensureAiConsent(context)) return;
          } else {
            await PrivacyChoices.setAllowed(false);
          }
          await _load();
        }),
      SwitchListTile(
        title: const LocalizedText(AppText.allowAiCoachingAndMealPlans),
        subtitle: const LocalizedText(AppText.shareRelevantProfileAndNutritionDataWithGoogleGemini),
        value: _assistantAllowed ?? false,
        onChanged: _assistantAllowed == null ? null : (v) async {
          if (v) {
            if (!await PrivacyChoices.ensureAssistantConsent(context)) return;
          } else {
            await PrivacyChoices.setAssistantAllowed(false);
          }
          await _load();
        },
      ),
      ListTile(
        leading: const Icon(Icons.download_outlined),
        title: const LocalizedText(AppText.exportData),
        subtitle: Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).privacyExportSubtitle),
        onTap: () async {
          try { await shareAccountExport(AccountExportFormat.json); }
          catch (_) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).privacyExportError)));
            }
          }
        },
      ),
      ListTile(title: const LocalizedText(AppText.privacyRequests),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const PrivacyRequestScreen()),
        )),
    ]),
  );
}
