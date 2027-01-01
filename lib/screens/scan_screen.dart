import '../widgets/localized_phrase.dart';
import '../widgets/localized_text.dart';
import 'text_meal_screen.dart';
import 'dart:async';
import 'dart:io';
import '../l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:camera/camera.dart';
import 'package:image_picker/image_picker.dart';
import '../services/scan_image_preparer.dart';
import 'package:permission_handler/permission_handler.dart';
import '../core/app_nav.dart';
import '../core/haptics.dart';
import '../core/theme.dart';
import '../ui/stitch/stitch_tokens.dart';
import '../ui/stitch/stitch_widgets.dart';
import '../services/scan_gate.dart';
import '../data/scan_analysis_repository.dart';
import '../services/meal_store.dart';
import '../services/subscription_service.dart';
import '../widgets/animations.dart';
import '../widgets/gradient_button.dart';
import 'barcode_scan_screen.dart';
import 'scan_history_screen.dart';
import 'settings_screen.dart';
import 'result_screen.dart';
import 'subscription_screen.dart';
import '../services/crash_reporting.dart';

class ScanScreen extends StatefulWidget {
  const ScanScreen({
    super.key,
    this.allowance = const LocalScanAllowance(),
    this.waitForTabVisibility = false,
  });

  final ScanAllowance allowance;
  final bool waitForTabVisibility;

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> with WidgetsBindingObserver {
  CameraController? _controller;
  List<CameraDescription> _cameras = [];
  bool _initialized = false;
  bool _cameraError = false;
  bool _cameraStarting = false;
  bool _openingBarcode = false;

  /// Torch state for the round button at the bottom left of the viewfinder.
  /// Tracked here, not read back from the controller, because some devices
  /// accept `setFlashMode` and then report `off` anyway.
  bool _torchOn = false;

  /// True when camera access is permanently blocked ("Don't ask again") — in
  /// that state request() never re-shows the dialog, so the user must be
  /// sent to the system Settings screen instead.
  bool _cameraPermanentlyDenied = false;
  // Seed from Home's shared Pro counter. Unknown/free accounts start at zero,
  // so the camera badge never flashes a false daily allowance before refresh.
  late int _scansLeft;
  String? _capturedImagePath;
  Timer? _previewTimer;
  Timer? _activationTimer;
  Timer? _resumeTimer;
  bool _activated = false;
  Future<void>? _scanLoad;

  void _scheduleFirstActivation() {
    if (_activated || _activationTimer != null) return;
    _activationTimer = Timer(const Duration(milliseconds: 220), () {
      _activationTimer = null;
      if (!mounted || (widget.waitForTabVisibility && !scanTabVisible.value)) {
        return;
      }
      _activated = true;
      unawaited(_loadScans());
      if (SubscriptionService.instance.isPro) unawaited(_startCamera());
    });
  }

  @override
  void initState() {
    super.initState();
    _scansLeft =
        widget.allowance.remaining.value ??
        (SubscriptionService.instance.isPro ? ScanGate.dailyLimit : 0);
    WidgetsBinding.instance.addObserver(this);
    // A prebuilt hidden tab must never request camera permission. Start
    // native work only after the visible tab transition has settled.
    if (!widget.waitForTabVisibility || scanTabVisible.value) {
      _scheduleFirstActivation();
    }
    // Refresh scan count when data changes (e.g. after subscribing)
    MealStore.instance.changeNotifier.addListener(_onDataChanged);
    SubscriptionService.instance.addListener(_onAccessChanged);
    // The camera is paused while another tab is on screen instead of the tab
    // being torn down, so coming back resumes the preview instantly instead of
    // re-opening the camera (which showed black for a second or two).
    scanTabVisible.addListener(_onScanVisibilityChanged);
  }

  void _onScanVisibilityChanged() {
    final controller = _controller;
    final hasCamera = controller != null && controller.value.isInitialized;
    if (!scanTabVisible.value) {
      _activationTimer?.cancel();
      _activationTimer = null;
      _resumeTimer?.cancel();
      if (hasCamera) controller.pausePreview();
      // Leaving the tab drops the torch: coming back to a camera that is
      // silently lighting the room reads as a bug, not as a saved setting.
      if (_torchOn) _setTorch(false);
      return;
    }
    if (!_activated) {
      _scheduleFirstActivation();
      return;
    }
    // Native camera and allowance work can contend with the tab transition.
    // Resume once it settles, and cancel if another tab is selected first.
    _resumeTimer?.cancel();
    _resumeTimer = Timer(const Duration(milliseconds: 220), () {
      if (!mounted || !scanTabVisible.value) return;
      unawaited(_loadScans());
      final live = _controller;
      if (live != null && live.value.isInitialized) {
        unawaited(live.resumePreview());
      } else if (SubscriptionService.instance.isPro && !_cameraError) {
        unawaited(_startCamera());
      }
    });
  }

  void _onAccessChanged() {
    if (!mounted) return;
    if (!SubscriptionService.instance.isPro) {
      final controller = _controller;
      _controller = null;
      if (controller != null) unawaited(controller.dispose());
      setState(() {
        _initialized = false;
        _cameraError = false;
        _capturedImagePath = null;
      });
      _previewTimer?.cancel();
    } else {
      setState(() {});
      if (_activated && scanTabVisible.value) unawaited(_startCamera());
    }
  }

  void _onDataChanged() {
    if (_activated && (!widget.waitForTabVisibility || scanTabVisible.value)) {
      unawaited(_loadScans());
    }
  }

  /// Flips the torch on or off. Best-effort: a device that refuses
  /// `setFlashMode` keeps the button in its previous state rather than
  /// claiming a light that is not on.
  Future<void> _setTorch(bool on) async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    try {
      await controller.setFlashMode(on ? FlashMode.torch : FlashMode.off);
      if (mounted) setState(() => _torchOn = on);
    } catch (e) {
      logDiagnostic('Torch unavailable: $e');
    }
  }

  void _toggleTorch() {
    HapticFeedback.selectionClick();
    _setTorch(!_torchOn);
  }

  /// Opens the barcode scanner. Database lookups do not use the AI allowance.
  Future<void> _openBarcode() async {
    if (_openingBarcode) return;
    _openingBarcode = true;
    unawaited(HapticFeedback.lightImpact());
    final photoCamera = _controller;
    setState(() {
      _controller = null;
      _initialized = false;
      _torchOn = false;
    });
    try {
      await photoCamera?.dispose();
      if (!mounted) return;
      await Navigator.push(context, habitFlowRoute(const BarcodeScanScreen()));
    } finally {
      _openingBarcode = false;
      if (mounted) {
        await _startCamera();
        unawaited(_loadScans());
      }
    }
  }

  @override
  void dispose() {
    _activationTimer?.cancel();
    _resumeTimer?.cancel();
    _previewTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    MealStore.instance.changeNotifier.removeListener(_onDataChanged);
    SubscriptionService.instance.removeListener(_onAccessChanged);
    scanTabVisible.removeListener(_onScanVisibilityChanged);
    _controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _activationTimer?.cancel();
      _activationTimer = null;
      _resumeTimer?.cancel();
      final live = _controller;
      if (live != null && live.value.isInitialized) {
        unawaited(live.pausePreview());
      }
      return;
    }
    if (widget.waitForTabVisibility && !scanTabVisible.value) return;
    if (!_activated) {
      _scheduleFirstActivation();
      return;
    }
    final live = _controller;
    if (live != null && live.value.isInitialized) {
      unawaited(live.resumePreview());
    }
  }

  Future<void> _loadScans() => _scanLoad ??= _readScans().whenComplete(() {
    _scanLoad = null;
  });

  Future<void> _readScans() async {
    try {
      await widget.allowance.refreshFromServer();
      final remaining = await widget.allowance.getScansRemaining();
      if (mounted && remaining != _scansLeft) {
        setState(() => _scansLeft = remaining);
      }
    } catch (error, stack) {
      logError('ScanScreen._readScans', error, stack);
    }
  }

  Future<void> _startCamera() async {
    if (!mounted ||
        (widget.waitForTabVisibility && !scanTabVisible.value) ||
        _cameraStarting ||
        _controller != null ||
        !SubscriptionService.instance.isPro) {
      return;
    }
    _cameraStarting = true;
    try {
      await _initCamera();
    } catch (e, st) {
      logError('ScanScreen._startCamera', e, st);
      if (mounted) setState(() => _cameraError = true);
    } finally {
      _cameraStarting = false;
      // A rapid leave/re-enter can happen while an obsolete native camera
      // initialization is being disposed. Retry once it has finished.
      if (mounted &&
          _controller == null &&
          !_cameraError &&
          SubscriptionService.instance.isPro &&
          (!widget.waitForTabVisibility || scanTabVisible.value)) {
        _resumeTimer?.cancel();
        _resumeTimer = Timer(const Duration(milliseconds: 220), () {
          if (mounted) unawaited(_startCamera());
        });
      }
    }
  }

  Future<void> _initCamera() async {
    final status = await Permission.camera.request();
    if (!mounted ||
        !SubscriptionService.instance.isPro ||
        (widget.waitForTabVisibility && !scanTabVisible.value)) {
      return;
    }
    if (status.isPermanentlyDenied) {
      // request() will NEVER re-show the dialog from this state — the only
      // way out is the system Settings screen.
      setState(() {
        _cameraError = true;
        _cameraPermanentlyDenied = true;
      });
      return;
    }
    if (status.isDenied || status.isRestricted) {
      setState(() {
        _cameraError = true;
        _cameraPermanentlyDenied = false;
      });
      return;
    }
    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        if (mounted) setState(() => _cameraError = true);
        return;
      }
      if (!mounted ||
          !SubscriptionService.instance.isPro ||
          (widget.waitForTabVisibility && !scanTabVisible.value)) {
        return;
      }
      final controller = CameraController(
        _cameras.first,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      try {
        await controller.initialize();
      } catch (error, stack) {
        try {
          await controller.dispose();
        } catch (disposeError, disposeStack) {
          logError(
            'ScanScreen.disposeFailedCamera',
            disposeError,
            disposeStack,
          );
        }
        Error.throwWithStackTrace(error, stack);
      }
      if (mounted &&
          SubscriptionService.instance.isPro &&
          (!widget.waitForTabVisibility || scanTabVisible.value)) {
        setState(() {
          _controller = controller;
          _initialized = true;
          _cameraError = false;
          _cameraPermanentlyDenied = false;
        });
        // The tab may have been left while the camera was still opening.
        // The visibility check above also covers a tab change during init.
      } else {
        // Screen went away mid-initialize — don't leak the camera.
        await controller.dispose();
      }
    } catch (error, stack) {
      logError('ScanScreen._initCamera', error, stack);
      if (mounted) setState(() => _cameraError = true);
    }
  }

  /// Re-request camera permission and re-initialize the preview. Used by the
  /// "Grant Camera Access" button on the camera-unavailable screen so a user
  /// who dismissed the first prompt (or denied it) can try again in-app.
  Future<void> _retryCamera() async {
    setState(() {
      _cameraError = false;
      _initialized = false;
      _cameraPermanentlyDenied = false;
    });
    await _startCamera();
  }

  /// Opens the system Settings so a permanently-blocked camera can be
  /// re-enabled manually (request() never re-prompts from that state).
  Future<void> _openCameraSettings() async {
    await openAppSettings();
    // Re-check after the user returns from Settings.
    if (mounted) {
      setState(() {
        _cameraError = false;
        _initialized = false;
        _cameraPermanentlyDenied = false;
      });
      await _startCamera();
    }
  }

  void _navigateToResult(String path) {
    if (!mounted) return;
    // Pause the viewfinder while the result card is on top of it. A live
    // CameraPreview painting under a pushed route is what makes the hand-off
    // flash black on some devices; resuming on return also means the preview
    // is warm instead of re-opening the camera.
    final controller = _controller;
    final hadPreview = controller != null && controller.value.isInitialized;
    if (hadPreview) unawaited(controller.pausePreview());
    // The app-wide slide, not a route of its own: this page used to dissolve in
    // over 500 ms while every other push slid, which made the camera the one
    // place that entered differently (and the one place that also left
    // differently on back).
    //
    // What kept the fade around was the camera black flash: during a slide the
    // outgoing page is still on screen, and a paused preview texture can paint
    // black there. The captured photo is left on screen for the whole hand-off
    // (it is the Hero source, so it is what the slide uncovers on the left),
    // and cleared only once the result is popped — the camera texture is never
    // the thing sliding out.
    Navigator.push(
      context,
      habitFlowRoute(
        ResultScreen(imagePath: path, scanAllowance: widget.allowance),
      ),
    ).whenComplete(() {
      if (!mounted) return;
      setState(() => _capturedImagePath = null);
      final live = _controller;
      if (hadPreview &&
          live != null &&
          live.value.isInitialized &&
          scanTabVisible.value) {
        unawaited(live.resumePreview());
      }
    });
  }

  /// Leaves the scanner.
  ///
  /// The Scan screen is the shell's TAB, not a pushed route. `Navigator.pop`
  /// from a tab popped the shell's root route instead, leaving the app with an
  /// empty navigator — a black screen with no way back. Only pop when this
  /// screen really was pushed (the Home "Snap" action used to do that); from
  /// the tab, go Home.
  void _closeScanner() {
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop();
      return;
    }
    openShellTab(0);
  }

  void _showPreview(String path) {
    setState(() => _capturedImagePath = path);
    // Auto-navigate after a brief look at the shot. The preview is NOT cleared
    // here: it stays as the Hero source and as what the slide uncovers, and
    // _navigateToResult clears it when the result comes back.
    _previewTimer?.cancel();
    _previewTimer = Timer(const Duration(milliseconds: 500), () {
      if (mounted) _navigateToResult(path);
    });
  }

  /// Normalize camera and gallery photos through the same path. Gallery
  /// pickers can return the original file on some Android providers, so their
  /// maxWidth/quality hints alone are not a reliable upload-size guarantee.
  Future<String> _prepareScanImage(XFile image) async {
    final sourceBytes = await image.readAsBytes();
    final scanBytes = await compute(
      prepareScanImageBytes,
      sourceBytes,
      debugLabel: 'prepare-scan-image',
    );
    final tempFile = File(
      '${Directory.systemTemp.path}/food_${DateTime.now().microsecondsSinceEpoch}.jpg',
    );
    await tempFile.writeAsBytes(scanBytes, flush: true);
    return tempFile.path;
  }

  Future<void> _capture() async {
    unawaited(HapticFeedback.lightImpact());
    if (!await widget.allowance.canScan()) {
      if (mounted) _showLimitDialog();
      return;
    }
    if (_controller == null || !_controller!.value.isInitialized) return;
    try {
      unawaited(HapticFeedback.mediumImpact());
      final xfile = await _controller!.takePicture();
      final scanPath = await _prepareScanImage(xfile);
      // Scan is only counted AFTER successful AI analysis (in ResultScreen),
      // so failed analyses don't consume the daily Pro allowance.
      if (mounted) {
        _showPreview(scanPath);
      }
    } catch (e, st) {
      // The raw exception used to be shown here, which is the one place in the
      // app that leaks internals to the user (a camera plugin message reads as
      // a bug report, not an explanation). The detail goes to Crashlytics and
      // the user gets something they can act on.
      logError('ScanScreen._capture', e, st);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const LocalizedText(
              AppText.uiCouldNotTakeThePhotoTryAgain50079f,
            ),
            backgroundColor: MacroSnapTheme.neonPink,
          ),
        );
      }
    }
  }

  Future<void> _pickFromGallery() async {
    if (!await widget.allowance.canScan()) {
      if (mounted) _showLimitDialog();
      return;
    }
    unawaited(HapticFeedback.lightImpact());
    final picker = ImagePicker();
    // Higher resolution feeds the AI more detail for accurate recognition
    // (512px was too small for fine details like desserts and packaged food).
    final image = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      imageQuality: 82,
    );
    if (image != null && mounted) {
      try {
        final scanPath = await _prepareScanImage(image);
        // Scan is only counted AFTER successful AI analysis (in ResultScreen),
        // so failed analyses don't consume the daily Pro allowance.
        if (mounted) {
          _showPreview(scanPath);
        }
      } catch (e, st) {
        logError('ScanScreen._pickFromGallery', e, st);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const LocalizedText(
                AppText.uiCouldNotPrepareThatPhotoTryAnother407b7a,
              ),
              backgroundColor: MacroSnapTheme.neonPink,
            ),
          );
        }
      }
    }
  }

  void _showLimitDialog() {
    unawaited(Haptics.light());
    final isPro = SubscriptionService.instance.isPro;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        icon: const Icon(Icons.bolt_rounded, color: StitchTokens.emberOrange),
        title: Text(
          isPro ? 'Daily scan limit reached' : 'Scanning requires Pro',
          textAlign: TextAlign.center,
        ),
        content: Text(
          isPro
              ? 'You’ve used all ${ScanGate.dailyLimit} Pro scans for today. Your allowance resets at midnight.'
              : 'Choose a MacroSnap Pro plan for AI scans and barcode lookups. AI scans have a separate daily allowance.',
          textAlign: TextAlign.center,
        ),
        actions: [
          GradientButton(
            label: appLabel(context, AppText.uiLabelf02041fe47c6),
            onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.push(
                context,
                habitFlowRoute(const SubscriptionScreen()),
              );
            },
          ),
          const SizedBox(height: StitchTokens.gutterXs),
          Center(
            child: TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const LocalizedText(AppText.maybeLater),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (!SubscriptionService.instance.isPro) {
      return Scaffold(
        backgroundColor: StitchTokens.surface,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(StitchTokens.pageMargin),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 448),
                child: Container(
                  padding: const EdgeInsets.all(StitchTokens.gutterXl),
                  decoration: StitchTokens.cardDecoration(),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.lock_outline_rounded,
                        color: StitchTokens.emberOrange,
                        size: 36,
                      ),
                      const SizedBox(height: StitchTokens.gutterMd),
                      LocalizedText(
                        AppText.uiScanningRequiresPro9c6fda,
                        style: StitchTokens.titleMd.copyWith(
                          color: StitchTokens.onSurface,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: StitchTokens.gutterSm),
                      LocalizedPhrase(
                        AppPhrase.uiPhrase8142d5e91a58,
                        [ScanGate.dailyLimit.toString()],
                        style: StitchTokens.bodyMd.copyWith(
                          color: StitchTokens.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: StitchTokens.gutterLg),
                      TextButton.icon(
                        onPressed: () => Navigator.push(
                          context,
                          habitFlowRoute(const TextMealScreen()),
                        ),
                        icon: const Icon(Icons.edit_note_rounded),
                        label: Text(
                          (AppLocalizations.of(context) ??
                                  lookupAppLocalizations(const Locale('en')))
                              .scanTextMode,
                        ),
                      ),
                      _historyButton(),
                      GradientButton(
                        label: appLabel(context, AppText.uiViewProPlans04a50a),
                        onPressed: () => Navigator.push(
                          context,
                          habitFlowRoute(const SubscriptionScreen()),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (_cameraError) {
      return Scaffold(
        backgroundColor: isDark
            ? MacroSnapTheme.surfaceDark
            : MacroSnapTheme.surfaceLight,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            tooltip: appLabel(context, AppText.uiLabel929d4aafa630),
            icon: const Icon(
              Icons.close_rounded,
              color: Colors.white,
              size: 24,
            ),
            onPressed: _closeScanner,
          ),
        ),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.videocam_off_rounded,
                  color: MacroSnapTheme.textTertiary(context),
                  size: 64,
                ),
                const SizedBox(height: 16),
                LocalizedText(
                  AppText.uiCameraUnavailable06cc3b,
                  style: TextStyle(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.8)
                        : const Color(0xFF475569),
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                LocalizedText(
                  AppText.uiAllowCameraAccessToScanYourMealscd7fb6,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: MacroSnapTheme.textSecondary(context),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 24),
                if (_cameraPermanentlyDenied)
                  FilledButton.icon(
                    onPressed: _openCameraSettings,
                    icon: const Icon(Icons.settings_rounded),
                    label: const LocalizedText(AppText.uiOpenSettings3f9401),
                    style: FilledButton.styleFrom(
                      backgroundColor: MacroSnapTheme.neonPink,
                      foregroundColor: Colors.white,
                    ),
                  )
                else
                  FilledButton.icon(
                    onPressed: _retryCamera,
                    icon: const Icon(Icons.camera_alt_rounded),
                    label: const LocalizedText(
                      AppText.uiGrantCameraAccessfb2304,
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: MacroSnapTheme.neonGreen,
                      foregroundColor: Colors.black,
                    ),
                  ),
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: _pickFromGallery,
                  icon: const Icon(Icons.photo_library_rounded),
                  label: const LocalizedText(AppText.uiChooseFromGalleryaa682b),
                ),
                _historyButton(),
                TextButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    habitFlowRoute(const TextMealScreen()),
                  ),
                  icon: const Icon(Icons.edit_note_rounded),
                  label: Text(
                    (AppLocalizations.of(context) ??
                            lookupAppLocalizations(const Locale('en')))
                        .scanTextMode,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (!_initialized) {
      return Scaffold(
        backgroundColor: isDark
            ? MacroSnapTheme.surfaceDark
            : MacroSnapTheme.surfaceLight,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(color: MacroSnapTheme.neonGreen),
              const SizedBox(height: 16),
              Text(
                appLabel(context, AppText.uiLabel5a3a41d42914),
                style: TextStyle(color: MacroSnapTheme.textSecondary(context)),
              ),
            ],
          ),
        ),
      );
    }

    if (_capturedImagePath == null) return _buildLiveCamera();

    return Scaffold(
      backgroundColor: MacroSnapTheme.surfaceDark,
      body: Stack(
        children: [
          // ─── Captured Image Preview (Hero source) ─────────
          if (_capturedImagePath != null)
            Positioned.fill(
              child: Semantics(
                button: true,
                label: appLabel(context, AppText.uiLabel6347465d2a86),
                child: GestureDetector(
                  onTap: () {
                    _previewTimer?.cancel();
                    // Same hand-off as the auto timer: the photo stays until
                    // the result is popped.
                    if (mounted) _navigateToResult(_capturedImagePath!);
                  },
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Hero(
                        tag: 'food_image_$_capturedImagePath',
                        child: Image.file(
                          File(_capturedImagePath!),
                          fit: BoxFit.cover,
                          cacheWidth: scanImageMaxEdge,
                          // Keep the preview area dark if the temp file vanished
                          // between capture and paint.
                          errorBuilder: (_, _, _) => const ColoredBox(
                            color: MacroSnapTheme.surfaceDark,
                          ),
                        ),
                      ),
                      // Dark overlay + hint text
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.6),
                              Colors.transparent,
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 40,
                        left: 0,
                        right: 0,
                        child: Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.8),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.auto_awesome_rounded,
                                    color: MacroSnapTheme.neonGreen,
                                    size: 18,
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    appLabel(
                                      context,
                                      AppText.uiLabelc5e00c629e92,
                                    ),
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            LocalizedText(
                              AppText.uiTapAnywhereToContinueb069fb,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _openScanHistory() {
    Navigator.push(context, habitFlowRoute(const ScanHistoryScreen()));
  }

  Widget _historyButton() => TextButton.icon(
    onPressed: _openScanHistory,
    icon: const Icon(Icons.history_rounded),
    label: const LocalizedText(AppText.uiScanHistoryfdd344),
  );

  Widget _buildLiveCamera() {
    final strings =
        AppLocalizations.of(context) ??
        lookupAppLocalizations(const Locale('en'));
    final scans = SubscriptionService.instance.isPro
        ? '$_scansLeft left today'
        : 'Pro only';
    return Scaffold(
      backgroundColor: StitchTokens.surface,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: StitchTokens.gutterMd),
          children: [
            StitchHeader(
              label: strings.aiCameraLabel,
              headline: strings.scanMealTitle,
              actions: [
                StitchBadge(value: scans, label: scans),
                StitchIconButton(
                  icon: Icons.settings_outlined,
                  label: appLabel(context, AppText.uiLabelca381c1e76e6),
                  onTap: () => Navigator.push(
                    context,
                    habitFlowRoute(const SettingsScreen()),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: StitchTokens.pageMargin,
              ),
              child: Column(
                children: [
                  _scanModeSelector(),
                  const SizedBox(height: StitchTokens.gutterXl),
                  _buildViewfinder(),
                  const SizedBox(height: StitchTokens.gutterMd),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      IconButton.filledTonal(
                        tooltip: _torchOn ? 'Turn flash off' : 'Turn flash on',
                        icon: Icon(
                          _torchOn
                              ? Icons.flash_on_rounded
                              : Icons.flash_off_rounded,
                        ),
                        onPressed: _toggleTorch,
                      ),
                      IconButton(
                        tooltip: appLabel(context, AppText.uiLabel7100ac9979a6),
                        onPressed: _capture,
                        style: IconButton.styleFrom(
                          fixedSize: const Size.square(80),
                          backgroundColor: StitchTokens.primaryContainer,
                          foregroundColor: StitchTokens.onPrimaryContainer,
                          side: const BorderSide(
                            color: StitchTokens.surfaceContainerHigh,
                            width: 4,
                          ),
                        ),
                        icon: const Icon(Icons.photo_camera_rounded, size: 28),
                      ),
                      IconButton.filledTonal(
                        tooltip: appLabel(context, AppText.uiScanHistoryfdd344),
                        icon: const Icon(Icons.history_rounded),
                        onPressed: _openScanHistory,
                      ),
                    ],
                  ),
                  TextButton.icon(
                    onPressed: _pickFromGallery,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const LocalizedText(
                      AppText.uiChooseFromGallery763abb,
                    ),
                  ),
                  _historyButton(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _scanModeSelector() {
    final strings =
        AppLocalizations.of(context) ??
        lookupAppLocalizations(const Locale('en'));
    Widget option(
      IconData icon,
      Widget label, {
      bool selected = false,
      VoidCallback? onTap,
    }) {
      return Semantics(
        selected: selected,
        button: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(StitchTokens.radiusFull),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: selected
                      ? StitchTokens.emberOrange
                      : StitchTokens.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                DefaultTextStyle(
                  style: StitchTokens.labelLg.copyWith(
                    color: selected
                        ? StitchTokens.onSurface
                        : StitchTokens.onSurfaceVariant,
                  ),
                  child: label,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: StitchTokens.cardSurface,
        borderRadius: BorderRadius.circular(StitchTokens.radiusFull),
      ),
      padding: const EdgeInsets.all(4),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Container(
            decoration: BoxDecoration(
              color: StitchTokens.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(StitchTokens.radiusFull),
            ),
            child: option(
              Icons.photo_camera_rounded,
              Text(strings.scanPhotoMode),
              selected: true,
            ),
          ),
          option(
            Icons.qr_code_scanner_rounded,
            Text(strings.scanBarcodeMode),
            onTap: _openBarcode,
          ),
          option(
            Icons.edit_note_rounded,
            Text(strings.scanTextMode),
            onTap: () =>
                Navigator.push(context, habitFlowRoute(const TextMealScreen())),
          ),
        ],
      ),
    );
  }

  Widget _buildViewfinder() {
    final camera = _controller;
    final previewSize = camera?.value.previewSize;
    final portrait = MediaQuery.orientationOf(context) == Orientation.portrait;
    return ClipRRect(
      borderRadius: StitchTokens.borderXl,
      child: AspectRatio(
        aspectRatio: 3 / 4,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: StitchTokens.surfaceContainerLowest),
            if (camera != null &&
                camera.value.isInitialized &&
                previewSize != null)
              FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: portrait ? previewSize.height : previewSize.width,
                  height: portrait ? previewSize.width : previewSize.height,
                  child: CameraPreview(camera),
                ),
              ),
            const IgnorePointer(
              child: CustomPaint(painter: _ViewfinderFramePainter()),
            ),
            const Align(
              alignment: Alignment.bottomCenter,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      StitchTokens.surfaceContainerLowest,
                    ],
                  ),
                ),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20, 24, 20, 12),
                  child: LocalizedText(
                    AppText.uiCenterYourPlateInFrameForInstant80ba24,
                    textAlign: TextAlign.center,
                    style: StitchTokens.bodyMd,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Paints the rounded Stitch frame over the live camera without intercepting taps.
class _ViewfinderFramePainter extends CustomPainter {
  const _ViewfinderFramePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final border = Paint()
      ..color = StitchTokens.outlineVariant
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        (Offset.zero & size).deflate(0.5),
        const Radius.circular(24),
      ),
      border,
    );
    final edge = Paint()
      ..color = StitchTokens.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    const inset = StitchTokens.gutterXl;
    final path = Path()
      ..moveTo(0, 28)
      ..lineTo(0, 8)
      ..quadraticBezierTo(0, 0, 8, 0)
      ..lineTo(28, 0);
    for (final (x, y, sx, sy) in [
      (inset, inset, 1.0, 1.0),
      (size.width - inset, inset, -1.0, 1.0),
      (inset, size.height - inset, 1.0, -1.0),
      (size.width - inset, size.height - inset, -1.0, -1.0),
    ]) {
      canvas.save();
      canvas.translate(x, y);
      canvas.scale(sx, sy);
      canvas.drawPath(path, edge);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ViewfinderFramePainter oldDelegate) => false;
}
