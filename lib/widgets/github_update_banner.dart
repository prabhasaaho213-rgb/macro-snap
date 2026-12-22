import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../services/billing_distribution.dart';
import '../services/github_release_updates.dart';
import '../ui/stitch/stitch_tokens.dart';

/// Checks public GitHub releases only in the separately distributed APK.
class GitHubUpdateBanner extends StatefulWidget {
  const GitHubUpdateBanner({super.key});

  @override
  State<GitHubUpdateBanner> createState() => _GitHubUpdateBannerState();
}

class _GitHubUpdateBannerState extends State<GitHubUpdateBanner>
    with WidgetsBindingObserver {
  String? _version;
  bool _checking = false;

  bool get _supported =>
      BillingDistribution.githubDirectBuild &&
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    if (_supported) {
      WidgetsBinding.instance.addObserver(this);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_check());
      });
    }
  }

  @override
  void dispose() {
    if (_supported) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_check());
  }

  Future<void> _check() async {
    if (_checking) return;
    _checking = true;
    try {
      final version = await GitHubReleaseUpdates.availableVersion();
      if (mounted && version != _version) setState(() => _version = version);
    } finally {
      _checking = false;
    }
  }

  Future<void> _dismiss() async {
    final version = _version;
    if (version == null) return;
    setState(() => _version = null);
    try {
      await GitHubReleaseUpdates.dismiss(version);
    } catch (_) {
      // Dismissal remains effective for this session.
    }
  }

  Future<void> _openRelease() async {
    final opened = await GitHubReleaseUpdates.openRelease();
    if (!opened && mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).releaseOpenError)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_supported || _version == null) return const SizedBox.shrink();
    final strings =
        AppLocalizations.of(context) ??
        lookupAppLocalizations(const Locale('en'));
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 8),
      padding: const EdgeInsets.all(14),
      decoration: StitchTokens.cardDecoration(
        borderRadius: StitchTokens.borderLg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(strings.githubUpdateAvailable, style: StitchTokens.titleMd),
          Text(
            '${strings.githubUpdateDetail} $_version',
            style: StitchTokens.bodyMd.copyWith(
              color: StitchTokens.onSurfaceVariant,
            ),
          ),
          OverflowBar(
            alignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: _dismiss,
                child: Text(strings.githubUpdateDismiss),
              ),
              FilledButton(
                onPressed: _openRelease,
                child: Text(strings.githubViewRelease),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
