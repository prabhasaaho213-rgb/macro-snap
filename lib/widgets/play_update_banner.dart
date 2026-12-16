import 'localized_text.dart';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import '../services/rate_us_service.dart';
import '../ui/stitch/stitch_tokens.dart';

enum _UpdatePhase { available, downloading, ready, installing, interrupted }

/// An optional Google Play update above the main navigation bar.
class PlayUpdateBanner extends StatefulWidget {
  const PlayUpdateBanner({super.key});

  @override
  State<PlayUpdateBanner> createState() => _PlayUpdateBannerState();
}

class _PlayUpdateBannerState extends State<PlayUpdateBanner>
    with WidgetsBindingObserver {
  static const _methods = MethodChannel('macrosnap/play_update');
  static const _events = EventChannel('macrosnap/play_update/events');

  StreamSubscription<dynamic>? _subscription;
  _UpdatePhase? _phase;
  int? _version;
  int? _dismissedVersion;
  bool _flexible = false;
  Timer? _checkTimeout;
  bool _acting = false;
  int _eventRevision = 0;
  double? _progress;

  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    if (!_supported) return;
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_check());
    });
  }

  @override
  void dispose() {
    if (_supported) WidgetsBinding.instance.removeObserver(this);
    _checkTimeout?.cancel();
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_check());
  }

  Future<void> _check() async {
    if (_checkTimeout != null || _acting) return;
    final revision = _eventRevision;
    final request = Timer(const Duration(seconds: 8), () {
      _checkTimeout = null;
    });
    _checkTimeout = request;
    try {
      final data = await _methods.invokeMapMethod<Object?, Object?>('check');
      if (!mounted ||
          !identical(_checkTimeout, request) ||
          revision != _eventRevision ||
          data == null) {
        return;
      }
      _accept(data);
      if (_phase != null) {
        _subscription ??= _events.receiveBroadcastStream().listen((event) {
          if (mounted && event is Map<Object?, Object?>) {
            _eventRevision++;
            _accept(event);
          }
        }, onError: (Object _) => unawaited(_check()));
      }
    } on PlatformException {
      // An unavailable Play Store or an offline check must not affect launch.
    } on MissingPluginException {
      // The native channel is only installed by the Android app.
    } finally {
      request.cancel();
      if (identical(_checkTimeout, request)) _checkTimeout = null;
    }
  }

  void _accept(Map<Object?, Object?> data) {
    final downloaded = data['downloaded'];
    final total = data['total'];
    final progress = downloaded is num && total is num && total > 0
        ? (downloaded / total).clamp(0.0, 1.0).toDouble()
        : null;
    setState(() {
      _phase = switch (data['phase']) {
        'available' => _UpdatePhase.available,
        'downloading' => _UpdatePhase.downloading,
        'ready' => _UpdatePhase.ready,
        'installing' => _UpdatePhase.installing,
        'interrupted' when _version != null => _UpdatePhase.interrupted,
        _ => null,
      };
      if (data['version'] case final int version) _version = version;
      if (data['flexible'] case final bool flexible) _flexible = flexible;
      _progress = progress;
    });
  }

  Future<void> _update() async {
    if (_acting) return;
    final completing = _phase == _UpdatePhase.ready;
    final revision = ++_eventRevision;
    setState(() => _acting = true);
    var succeeded = false;
    try {
      if (completing) {
        succeeded =
            await _methods
                .invokeMethod<bool>('complete')
                .timeout(const Duration(seconds: 15)) ==
            true;
      } else if (_flexible) {
        succeeded = await _methods.invokeMethod<bool>('start') == true;
      } else {
        succeeded = await RateUsService.openPlayStore();
      }
    } on PlatformException {
      // Keep the action available to retry after a Play Store error.
    } on MissingPluginException {
      // The app may have lost its Android host during the update.
    } on TimeoutException {
      // Keep the install action available if Play takes too long to answer.
    }
    if (!mounted) return;
    setState(() {
      _acting = false;
      // Play events can arrive before the native action returns. Keep the
      // newest event if the download has already advanced to another phase.
      if (succeeded && revision == _eventRevision) {
        if (completing) {
          _phase = _UpdatePhase.installing;
        } else if (_flexible) {
          _phase = _UpdatePhase.downloading;
          _progress = null;
        }
      }
    });
    if (!succeeded && (completing || !_flexible)) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            completing
                ? 'The update could not install. Try again.'
                : 'Google Play could not open. Try again.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final phase = _phase;
    if (phase == null ||
        ((phase == _UpdatePhase.available ||
                phase == _UpdatePhase.interrupted) &&
            _version != null &&
            _version == _dismissedVersion)) {
      return const SizedBox.shrink();
    }
    final colors = Theme.of(context).colorScheme;
    final (title, detail, icon) = switch (phase) {
      _UpdatePhase.available => (
        'Update available',
        'A new version of MacroSnap is available on Google Play.',
        Icons.system_update_rounded,
      ),
      _UpdatePhase.downloading => (
        'Downloading update',
        'You can keep using MacroSnap while it downloads.',
        Icons.downloading_rounded,
      ),
      _UpdatePhase.ready => (
        'Update ready',
        'Restart MacroSnap when you’re ready to install.',
        Icons.restart_alt_rounded,
      ),
      _UpdatePhase.installing => (
        'Installing update',
        'MacroSnap will restart when the update is installed.',
        Icons.system_update_rounded,
      ),
      _UpdatePhase.interrupted => (
        'Update interrupted',
        'You can try downloading the update again.',
        Icons.system_update_rounded,
      ),
    };
    final canDismiss =
        phase == _UpdatePhase.available || phase == _UpdatePhase.interrupted;
    final canAct = canDismiss || phase == _UpdatePhase.ready;
    final accent = MacroSnapTheme.accentText(
      context,
      MacroSnapTheme.neonOrange,
    );
    return Material(
      color: colors.surface,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 6, 12, 8),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
        decoration: StitchTokens.cardDecoration(
          color: StitchTokens.cardSurface,
          border: Border.all(color: accent.withValues(alpha: .45)),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2, right: 10),
                  child: Icon(icon, color: accent, size: 23),
                ),
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            color: colors.onSurface,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          detail,
                          style: TextStyle(
                            color: colors.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (phase == _UpdatePhase.downloading ||
                phase == _UpdatePhase.installing ||
                _acting)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: LinearProgressIndicator(
                  value: phase == _UpdatePhase.downloading ? _progress : null,
                  color: accent,
                  semanticsLabel: title,
                ),
              ),
            if (canAct && !_acting)
              OverflowBar(
                alignment: MainAxisAlignment.end,
                children: [
                  if (canDismiss)
                    TextButton(
                      onPressed: () => setState(() {
                        _dismissedVersion = _version;
                        _phase = null;
                      }),
                      child: Text(appLabel(context, AppText.uiLabel73b6e48a1b55)),
                    ),
                  FilledButton(
                    onPressed: _update,
                    child: Text(
                      phase == _UpdatePhase.ready
                          ? 'Restart and install'
                          : (_flexible ? 'Update' : 'Open Google Play'),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
