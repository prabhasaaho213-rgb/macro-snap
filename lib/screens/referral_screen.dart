import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart' show Share;

import '../core/haptics.dart';
import '../ui/stitch/stitch_tokens.dart';

/// App invitations share the public Play Store listing and carry no referral
/// code or subscription reward.
class ReferralScreen extends StatefulWidget {
  const ReferralScreen({super.key});

  @override
  State<ReferralScreen> createState() => _ReferralScreenState();
}

class _ReferralScreenState extends State<ReferralScreen> {
  static const _storeUrl =
      'https://play.google.com/store/apps/details?id=com.macrosnap.macro_snap';

  final GlobalKey _shareButtonKey = GlobalKey();
  bool _copied = false;
  bool _sharing = false;

  Future<void> _copyLink() async {
    await Haptics.light();
    try {
      await Clipboard.setData(const ClipboardData(text: _storeUrl));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not copy the app link.')),
      );
      return;
    }

    if (!mounted) return;
    setState(() => _copied = true);
    await Future<void>.delayed(const Duration(milliseconds: 1600));
    if (mounted) setState(() => _copied = false);
  }

  Future<void> _share() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      await Haptics.light();
      final renderObject = _shareButtonKey.currentContext?.findRenderObject();
      final box = renderObject is RenderBox ? renderObject : null;
      final sharePositionOrigin = box == null
          ? null
          : box.localToGlobal(Offset.zero) & box.size;
      await Share.share(
        'Share MacroSnap with friends to track meals, habits, and steps together.\n\n'
        '$_storeUrl',
        sharePositionOrigin: sharePositionOrigin,
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the share sheet.')),
      );
    } finally {
      if (mounted) setState(() => _sharing = false);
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
            tooltip: 'Go back',
            onPressed: () => Navigator.maybePop(context),
            icon: const Icon(Icons.arrow_back_rounded),
            style: IconButton.styleFrom(
              backgroundColor: StitchTokens.surfaceContainer,
              foregroundColor: StitchTokens.onSurfaceVariant,
              minimumSize: const Size(40, 40),
              maximumSize: const Size(40, 40),
              padding: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: StitchTokens.borderMd,
              ),
            ),
          ),
        ),
        title: const Text('Invite friends', style: StitchTokens.headlineMd),
        actions: const [SizedBox(width: 56)],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: const BoxDecoration(
              color: StitchTokens.surfaceContainer,
              borderRadius: StitchTokens.borderXl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: const BoxDecoration(
                        color: StitchTokens.surfaceContainerHigh,
                        borderRadius: StitchTokens.borderLg,
                      ),
                      child: const Icon(
                        Icons.group_add_rounded,
                        color: StitchTokens.emberOrange,
                        size: 26,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: const BoxDecoration(
                        color: StitchTokens.surfaceContainerHigh,
                        borderRadius: BorderRadius.all(Radius.circular(999)),
                      ),
                      child: Text(
                        'INVITE',
                        style: StitchTokens.labelSm.copyWith(
                          color: StitchTokens.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Invite friends to MacroSnap',
                  style: StitchTokens.displayLgMobile.copyWith(
                    color: StitchTokens.onSurface,
                  ),
                ),
                const SizedBox(height: StitchTokens.gutterMd),
                Text(
                  'Share MacroSnap with friends to track meals, habits, and steps together.',
                  style: StitchTokens.bodyMd.copyWith(
                    color: StitchTokens.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: StitchTokens.gutterLg),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: const BoxDecoration(
              color: StitchTokens.cardSurface,
              borderRadius: StitchTokens.borderXl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'APP DOWNLOAD LINK',
                  style: StitchTokens.labelSm.copyWith(
                    color: StitchTokens.secondary,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: StitchTokens.gutterMd),
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
                  decoration: const BoxDecoration(
                    color: StitchTokens.surfaceContainerHigh,
                    borderRadius: StitchTokens.borderLg,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'play.google.com',
                          style: StitchTokens.monoLg.copyWith(
                            color: StitchTokens.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: StitchTokens.gutterSm),
                      TextButton.icon(
                        onPressed: _copyLink,
                        style: TextButton.styleFrom(
                          backgroundColor: StitchTokens.surfaceContainerLow,
                          foregroundColor: StitchTokens.onSurface,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          shape: const StadiumBorder(),
                          minimumSize: const Size(0, 30),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: Icon(
                          _copied
                              ? Icons.check_rounded
                              : Icons.content_copy_rounded,
                          size: 14,
                        ),
                        label: Text(
                          _copied ? 'Copied' : 'Copy',
                          style: StitchTokens.labelSm,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: StitchTokens.gutterMd),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: _shareButtonKey,
                    onPressed: _sharing ? null : _share,
                    style: FilledButton.styleFrom(
                      backgroundColor: StitchTokens.primaryContainer,
                      foregroundColor: StitchTokens.onPrimaryContainer,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 16,
                      ),
                      minimumSize: const Size.fromHeight(56),
                      shape: const StadiumBorder(),
                    ),
                    icon: Icon(
                      _sharing
                          ? Icons.hourglass_top_rounded
                          : Icons.share_rounded,
                    ),
                    label: Text(_sharing ? 'Opening…' : 'Share invite link'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
