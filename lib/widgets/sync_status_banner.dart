import 'package:flutter/material.dart';

import '../services/sync_status_service.dart';
import '../ui/stitch/stitch_tokens.dart';

/// Visible recovery state for a failed cloud write or restore.
class SyncStatusBanner extends StatefulWidget {
  const SyncStatusBanner({super.key});

  @override
  State<SyncStatusBanner> createState() => _SyncStatusBannerState();
}

class _SyncStatusBannerState extends State<SyncStatusBanner> {
  bool _retrying = false;

  Future<void> _retry() async {
    if (_retrying) return;
    setState(() => _retrying = true);
    try {
      await SyncStatusService.instance.probeBackend();
    } finally {
      if (mounted) setState(() => _retrying = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: SyncStatusService.instance,
    builder: (context, _) {
      if (!SyncStatusService.instance.backendUnreachable) {
        return const SizedBox.shrink();
      }
      return Semantics(
        liveRegion: true,
        child: Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(
            StitchTokens.pageMargin,
            StitchTokens.gutterSm,
            StitchTokens.pageMargin,
            0,
          ),
          padding: const EdgeInsets.all(StitchTokens.gutterSm),
          decoration: BoxDecoration(
            color: StitchTokens.surfaceContainer,
            borderRadius: StitchTokens.borderLg,
            border: Border.all(color: StitchTokens.outlineVariant),
          ),
          child: Row(
            children: [
              const Icon(Icons.cloud_off_rounded, color: StitchTokens.primary),
              const SizedBox(width: StitchTokens.gutterSm),
              const Expanded(
                child: Text(
                  'Cloud sync paused. Changes are saved on this device.',
                  style: StitchTokens.labelSm,
                ),
              ),
              TextButton(
                onPressed: _retrying ? null : _retry,
                child: _retrying
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Retry'),
              ),
              IconButton(
                tooltip: 'Dismiss sync notice',
                onPressed: SyncStatusService.instance.dismiss,
                icon: const Icon(Icons.close_rounded, size: 18),
              ),
            ],
          ),
        ),
      );
    },
  );
}
