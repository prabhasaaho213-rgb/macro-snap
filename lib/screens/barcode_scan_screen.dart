import '../widgets/localized_phrase.dart';
import '../widgets/localized_text.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:uuid/uuid.dart';
import '../core/haptics.dart';
import '../ui/stitch/stitch_tokens.dart';
import '../models/meal_record.dart';
import '../services/barcode_db.dart';
import '../services/barcode_lookup.dart';
import '../services/food_catalog.dart';
import '../services/meal_store.dart';
import '../services/scan_history_store.dart';
import '../services/subscription_service.dart';
import '../widgets/animations.dart';
import 'manual_barcode_entry_screen.dart';
import 'subscription_screen.dart';

const double _barcodeReticleWidth = 256;
const double _barcodeReticleHeight = 128;

/// Turns a barcode product plus a portion into the meal that gets logged.
///
/// Barcode nutrition is always per 100 g, so everything is scaled by the eaten
/// weight — logging the raw per-100 g numbers was wrong for every packet that
/// is not eaten a whole 100 g at a time. Pure, so the arithmetic is testable
/// without a camera.
MealRecord mealFromBarcode(BarcodeFood food, int grams, {DateTime? now, String? id}) {
  final ratio = grams / 100.0;
  return MealRecord(
    id: id ?? 'barcode_${(now ?? DateTime.now()).millisecondsSinceEpoch}',
    date: now ?? DateTime.now(),
    name: food.name,
    category: food.brand,
    calories: (food.caloriesPer100g * ratio).round(),
    protein: food.proteinPer100g * ratio,
    carbs: food.carbsPer100g * ratio,
    fats: food.fatsPer100g * ratio,
    fiber: food.fiberPer100g * ratio,
    serving: '${grams}g',
  );
}

class BarcodeScanScreen extends StatefulWidget {
  /// The optional preview data is used only by the native Stitch review entry
  /// point; normal navigation always opens the live camera scanner.
  const BarcodeScanScreen({super.key, this.reviewFood, this.reviewGrams = 100});

  final BarcodeFood? reviewFood;
  final int reviewGrams;

  @override
  State<BarcodeScanScreen> createState() => _BarcodeScanScreenState();
}

class _BarcodeScanScreenState extends State<BarcodeScanScreen>
    with WidgetsBindingObserver {
  final _camera = MobileScannerController();
  BarcodeFood? _found;
  String? _historyId;
  DateTime? _historyDate;
  late final Future<String> _historyAccountKey = ScanHistoryStore.captureAccountKey();
  bool _logging = false;

  void _rememberBarcode(BarcodeFood food) {
    _historyId = 'barcode_${const Uuid().v4()}';
    _historyDate = DateTime.now();
    _saveBarcodeHistory(food);
  }

  void _saveBarcodeHistory(BarcodeFood food) {
    final id = _historyId;
    final date = _historyDate;
    final grams = _gramsOrNull;
    if (id == null || date == null || grams == null) return;
    unawaited(ScanHistoryStore.save(
      mealFromBarcode(food, grams, now: date, id: id),
      accountKey: _historyAccountKey,
    ));
  }
  bool _scanning = true;

  /// Set while a barcode is being resolved. Also stops the scanner for that
  /// moment, so one package does not fire five lookups and five dialogs.
  bool _lookingUp = false;
  String? _pendingCode;
  String? _lastFailedCode;
  bool _scanAccessChecked = false;
  bool _hasScanAccess = false;

  /// How many grams were eaten. Barcode nutrition is per 100 g, but a packet
  /// is never eaten a full 100 g at a time — without this the meal was logged
  /// as exactly 100 g every single scan, with no way to correct it.
  final TextEditingController _gramsCtrl = TextEditingController(text: '100');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final previewFood = widget.reviewFood;
    if (previewFood != null) {
      _found = previewFood;
      _pendingCode = previewFood.barcode;
      _scanning = false;
      _gramsCtrl.text = widget.reviewGrams.clamp(1, 2000).toString();
      _scanAccessChecked = true;
      _hasScanAccess = true;
    } else {
      unawaited(_checkScanAccess());
    }
  }

  Future<void> _checkScanAccess() async {
    final allowed = SubscriptionService.instance.isPro;
    if (!mounted) return;
    setState(() {
      _scanAccessChecked = true;
      _hasScanAccess = allowed;
      if (!allowed) _scanning = false;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_camera.value.hasCameraPermission || _found != null) return;
    if (state == AppLifecycleState.resumed) {
      unawaited(_camera.start());
    } else if (state == AppLifecycleState.inactive) {
      unawaited(_camera.stop());
    }
  }

  @override
  void dispose() {
    if (_found case final food?) _saveBarcodeHistory(food);
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_camera.dispose());
    _gramsCtrl.dispose();
    super.dispose();
  }

  /// The portion as typed, or null when it is empty or out of range.
  int? get _gramsOrNull {
    final typed = int.tryParse(_gramsCtrl.text.trim());
    if (typed == null || typed < 1 || typed > 2000) return null;
    return typed;
  }

  /// Live-preview fallback only. Logging goes through [_gramsOrNull], so an
  /// empty box can no longer silently log 100 g.
  int get _grams => _gramsOrNull ?? 100;

  double get _ratio => _grams / 100.0;

  void _setGrams(int grams) {
    setState(() => _gramsCtrl.text = grams.toString());
    HapticFeedback.selectionClick();
  }

  void _onDetect(BarcodeCapture capture) {
    if (!_scanning || _lookingUp) return;
    final code = capture.barcodes.firstOrNull?.rawValue;
    if (code == null || code.trim().isEmpty) return;
    final normalized = code.trim();
    if (_lastFailedCode == normalized) return;
    _lastFailedCode = null;
    _resolve(normalized);
  }

  /// Bundled table → Open Food Facts → manual entry.
  ///
  /// The bundled table only ever held a few dozen products, so nearly every
  /// real package used to land on "Product Not Found" with no way out. The
  /// remote lookup is what makes scanning work on an arbitrary label.
  Future<void> _resolve(String code) async {
    setState(() {
      _scanning = false;
      _lookingUp = true;
      _pendingCode = code;
    });
    unawaited(HapticFeedback.mediumImpact());

    BarcodeFood? food;
    try {
      // Database lookups never use the AI allowance.
      food = await BarcodeService.lookup(code);
    } catch (error) {
      if (!mounted) return;
      _lastFailedCode = code;
      final accessEnded =
          error is BarcodeCatalogException && error.statusCode == 403;
      final rateLimited =
          error is BarcodeCatalogException && error.statusCode == 429;
      setState(() {
        _lookingUp = false;
        _scanning = !accessEnded;
        _hasScanAccess = !accessEnded;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            accessEnded
                ? 'Barcode lookup requires Pro.'
                : rateLimited
                ? 'Too many barcode lookups. Please wait a minute and retry.'
                : appLabel(context, AppText.uiLabel80c9a552aaf6),
          ),
          behavior: SnackBarBehavior.floating,
          action: accessEnded
              ? null
              : SnackBarAction(
                  label: 'Retry',
                  onPressed: () {
                    if (!mounted) return;
                    _lastFailedCode = null;
                    _resolve(code);
                  },
                ),
        ),
      );
      return;
    }
    if (!mounted) return;

    if (food != null) {
      unawaited(HapticFeedback.heavyImpact());
      setState(() {
        _found = food;
        _lookingUp = false;
      });
      _rememberBarcode(food);
      return;
    }

    // Do not reopen manual entry repeatedly if the same unknown code stays
    // in the camera frame after the user cancels.
    setState(() {
      _lookingUp = false;
      _lastFailedCode = code;
    });
    await _enterManually(code);
  }

  Future<void> _log() async {
    final food = _found;
    if (food == null || _logging) return;
    final grams = _gramsOrNull;
    if (grams == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: LocalizedText(AppText.uiEnterHowManyGramsYouAte1e4e24c),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    setState(() => _logging = true);
    try {
      await MealStore.instance.add(mealFromBarcode(
        food, grams, id: _historyId,
      ));
      _saveBarcodeHistory(food);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        setState(() => _logging = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save meal. Please try again.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: StitchTokens.surface,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: _found != null
                  ? _buildResult()
                  : !_scanAccessChecked
                  ? const Center(child: CircularProgressIndicator())
                  : !_hasScanAccess
                  ? _buildProGate()
                  : _buildScanner(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      child: Row(
        children: [
          _headerButton(
            icon: Icons.arrow_back_rounded,
            tooltip: appLabel(context, AppText.uiLabel6aadac2f2b7a),
            onPressed: () => Navigator.maybePop(context),
          ),
          Expanded(
            child: LocalizedText(
              AppText.scanBarcode,
              textAlign: TextAlign.center,
              style: StitchTokens.headlineMd.copyWith(
                color: StitchTokens.onSurface,
              ),
            ),
          ),
          ValueListenableBuilder(
            valueListenable: _camera,
            builder: (context, state, _) {
              final on = state.torchState == TorchState.on;
              return _headerButton(
                icon: on
                    ? Icons.flashlight_on_rounded
                    : Icons.flashlight_off_rounded,
                tooltip: on ? 'Turn flashlight off' : 'Turn flashlight on',
                onPressed:
                    !state.isRunning ||
                        state.torchState == TorchState.unavailable
                    ? null
                    : _camera.toggleTorch,
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _headerButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback? onPressed,
  }) {
    return SizedBox(
      width: 40,
      height: 40,
      child: IconButton(
        onPressed: onPressed,
        tooltip: tooltip,
        icon: Icon(icon, size: 22),
        color: StitchTokens.onSurfaceVariant,
        style: IconButton.styleFrom(
          backgroundColor: StitchTokens.surfaceContainer,
          disabledBackgroundColor: StitchTokens.surfaceContainer,
          disabledForegroundColor: StitchTokens.onSurfaceVariant,
          shape: RoundedRectangleBorder(borderRadius: StitchTokens.borderMd),
          padding: EdgeInsets.zero,
        ),
      ),
    );
  }

  Widget _buildScanner() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        children: [
          _buildLiveViewfinder(),
          const Spacer(),
          LocalizedText(
            AppText.pointCameraAtBarcode,
            style: StitchTokens.titleMd,
          ),
          const SizedBox(height: 8),
          LocalizedText(
            AppText.uiKeepTheBarcodeInsideTheFrame,
            textAlign: TextAlign.center,
            style: StitchTokens.bodyMd.copyWith(
              color: StitchTokens.onSurfaceVariant,
            ),
          ),
          const Spacer(),
          if (_lastFailedCode != null)
            TextButton(
              onPressed: () => setState(() => _lastFailedCode = null),
              child: const LocalizedText(AppText.uiRetry),
            ),
          TextButton.icon(
            onPressed: _enterManually,
            icon: const Icon(Icons.keyboard_rounded, size: 18),
            label: const LocalizedText(AppText.enterItManually),
            style: TextButton.styleFrom(
              foregroundColor: StitchTokens.onSurfaceVariant,
              textStyle: StitchTokens.labelLg,
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveViewfinder() {
    return ClipRRect(
      borderRadius: StitchTokens.borderXl,
      child: SizedBox(
        height: 224,
        width: double.infinity,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final previewSize = constraints.biggest;
            final frameWidth = math.min(
              _barcodeReticleWidth,
              previewSize.width - 24,
            );
            final frameHeight = math.min(
              _barcodeReticleHeight,
              previewSize.height - 24,
            );
            final scanWindow = Rect.fromCenter(
              center: previewSize.center(Offset.zero),
              width: frameWidth,
              height: frameHeight,
            );
            return Stack(
              fit: StackFit.expand,
              children: [
                MobileScanner(
                  controller: _camera,
                  onDetect: _onDetect,
                  // Native barcode decoding is confined to the visible Stitch
                  // reticle; the rest of the camera preview is ignored.
                  scanWindow: scanWindow,
                  errorBuilder: (context, error, child) => _buildCameraError(),
                ),
                Center(
                  child: SizedBox(
                    width: frameWidth,
                    height: frameHeight,
                    child: CustomPaint(
                      painter: _BarcodeReticlePainter(),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.qr_code_scanner_rounded,
                            size: 48,
                            color: StitchTokens.onSurfaceVariant,
                          ),
                          if (_pendingCode case final code?) ...[
                            const SizedBox(height: 4),
                            Text(
                              code,
                              style: StitchTokens.monoSm.copyWith(
                                color: StitchTokens.success,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                if (_lookingUp)
                  Positioned.fill(
                    child: ColoredBox(
                      color: StitchTokens.surface.withValues(alpha: 0.6),
                      child: Center(
                        child: _LookupCard(code: _pendingCode ?? 'barcode'),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildMatchedViewfinder() {
    final code = _pendingCode ?? '';
    return Container(
      height: 224,
      width: double.infinity,
      decoration: BoxDecoration(
        color: StitchTokens.surfaceContainerLowest,
        borderRadius: StitchTokens.borderXl,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: _barcodeReticleWidth,
            height: _barcodeReticleHeight,
            child: CustomPaint(
              painter: _BarcodeReticlePainter(),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.qr_code_scanner_rounded,
                    size: 48,
                    color: StitchTokens.onSurfaceVariant,
                  ),
                  if (code.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      code,
                      style: StitchTokens.monoSm.copyWith(
                        color: StitchTokens.success,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: StitchTokens.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(StitchTokens.radiusFull),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  size: 14,
                  color: StitchTokens.success,
                ),
                const SizedBox(width: 4),
                LocalizedText(
                  AppText.productMatched,
                  style: StitchTokens.labelSm.copyWith(
                    color: StitchTokens.success,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Shown when the camera is missing, denied or crashes.
  ///
  /// The button above still works, so this is an explanation rather than a
  /// dead end.
  Widget _buildCameraError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.no_photography_rounded,
              size: 44,
              color: StitchTokens.onSurface,
            ),
            SizedBox(height: 14),
            LocalizedText(
              AppText.uiTheCameraIsNotAvailable,
              textAlign: TextAlign.center,
              style: StitchTokens.titleLg.copyWith(
                color: StitchTokens.onSurface,
              ),
            ),
            SizedBox(height: 8),
            LocalizedText(
              AppText.uiAllowCameraAccessInSettingsToScan1a1608,
              textAlign: TextAlign.center,
              style: StitchTokens.bodyMd.copyWith(
                color: StitchTokens.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Manual product entry does not use the AI allowance.
  Future<void> _enterManually([String barcode = '']) async {
    if (!mounted) return;
    setState(() => _scanning = false);
    final manual = await Navigator.push<BarcodeFood>(
      context,
      habitFlowRoute<BarcodeFood>(ManualBarcodeEntryScreen(barcode: barcode)),
    );
    if (!mounted) return;
    setState(() {
      _found = manual;
      _pendingCode = null;
      // Cancel means "back to scanning", not a dead end.
      _scanning = manual == null;
    });
    if (manual != null) _rememberBarcode(manual);
  }

  Widget _buildProGate() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_outline_rounded, size: 42),
            const SizedBox(height: 16),
            Text(
              appLabel(context, AppText.uiLabelf354303f4cb8),
              style: StitchTokens.titleLg,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Choose a MacroSnap Pro plan to look up barcodes. Database lookups do not use AI scans.',
              style: StitchTokens.bodyMd.copyWith(
                color: StitchTokens.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _openSubscription,
              child: const LocalizedText(AppText.uiViewProPlans04a50a),
            ),
          ],
        ),
      ),
    );
  }

  void _openSubscription() {
    unawaited(Haptics.tap());
    Navigator.push(context, habitFlowRoute(const SubscriptionScreen()));
  }

  Widget _buildResult() {
    final f = _found!;
    final calories = (f.caloriesPer100g * _ratio).round();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Column(
        children: [
          _buildMatchedViewfinder(),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: StitchTokens.cardDecoration(
              color: StitchTokens.surfaceContainer,
              borderRadius: StitchTokens.borderXl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (f.brand.isNotEmpty)
                            Text(
                              f.brand,
                              style: StitchTokens.labelSm.copyWith(
                                color: StitchTokens.onSurfaceVariant,
                              ),
                            ),
                          const SizedBox(height: 4),
                          Text(
                            f.name,
                            style: StitchTokens.titleLg.copyWith(
                              color: StitchTokens.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '$calories',
                          style: StitchTokens.headlineLg.copyWith(
                            color: StitchTokens.emberOrange,
                          ),
                        ),
                        LocalizedText(
                          AppText.uiKcaladda11,
                          style: StitchTokens.labelSm.copyWith(
                            color: StitchTokens.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _macroPill(
                        '${(f.proteinPer100g * _ratio).toStringAsFixed(1)}g',
                        appLabel(context, AppText.protein),
                        StitchTokens.macroProtein,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _macroPill(
                        '${(f.carbsPer100g * _ratio).toStringAsFixed(1)}g',
                        appLabel(context, AppText.carbs),
                        StitchTokens.macroCarbs,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _macroPill(
                        '${(f.fatsPer100g * _ratio).toStringAsFixed(1)}g',
                        appLabel(context, AppText.fats),
                        StitchTokens.macroFats,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    LocalizedText(
                      AppText.portionEaten,
                      style: StitchTokens.labelLg.copyWith(
                        color: StitchTokens.onSurface,
                      ),
                    ),
                    const Spacer(),
                    LocalizedPhrase(
                      AppPhrase.uiPhrase79331dfbc132,
                      [(f.caloriesPer100g.round()).toString()],
                      style: StitchTokens.monoSm.copyWith(
                        color: StitchTokens.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final grams in const [100, 200, 250]) ...[
                      Expanded(
                        child: _portionButton(
                          label: '${grams}g',
                          selected: _grams == grams,
                          onTap: () => _setGrams(grams),
                          monospace: true,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: _portionButton(
                        label: appLabel(context, AppText.uiLabel494ca78f7374),
                        selected: !const [100, 200, 250].contains(_grams),
                        onTap: _showCustomGrams,
                        monospace: false,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            height: 40,
            child: FilledButton(
              onPressed: _gramsOrNull == null ? null : _log,
              style: FilledButton.styleFrom(
                backgroundColor: StitchTokens.primaryContainer,
                foregroundColor: StitchTokens.onPrimaryContainer,
                disabledBackgroundColor: StitchTokens.surfaceContainerHigh,
                disabledForegroundColor: StitchTokens.onSurfaceVariant,
                shape: const StadiumBorder(),
                textStyle: StitchTokens.labelLg,
                padding: const EdgeInsets.symmetric(horizontal: 24),
              ),
              child: LocalizedPhrase(AppPhrase.uiPhrasea005a12dd6e3, [
                _grams.toString(),
                calories.toString(),
              ]),
            ),
          ),
          TextButton(
            onPressed: () => _enterManually(_pendingCode ?? ''),
            style: TextButton.styleFrom(
              foregroundColor: StitchTokens.onSurfaceVariant,
              textStyle: StitchTokens.labelLg,
            ),
            child: const LocalizedText(AppText.uiEnterNutritionLabelManually),
          ),
        ],
      ),
    );
  }

  Widget _macroPill(String amount, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      decoration: StitchTokens.cardDecoration(
        color: StitchTokens.macroTileSurface,
        borderRadius: BorderRadius.circular(StitchTokens.radiusLg),
      ),
      child: Column(
        children: [
          Text(amount, style: StitchTokens.monoSm.copyWith(color: color)),
          const SizedBox(height: 4),
          Text(
            label,
            style: StitchTokens.labelSm.copyWith(
              color: StitchTokens.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _portionButton({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    required bool monospace,
  }) {
    return Material(
      color: selected
          ? StitchTokens.primaryContainer
          : StitchTokens.surfaceContainerLow,
      borderRadius: StitchTokens.borderMd,
      child: InkWell(
        onTap: onTap,
        borderRadius: StitchTokens.borderMd,
        child: SizedBox(
          height: 36,
          child: Center(
            child: Text(
              label,
              style: (monospace ? StitchTokens.monoSm : StitchTokens.labelSm)
                  .copyWith(
                    color: selected
                        ? StitchTokens.onPrimaryContainer
                        : StitchTokens.onSurfaceVariant,
                  ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showCustomGrams() async {
    final input = TextEditingController(text: _grams.toString());
    final grams = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: StitchTokens.surfaceContainer,
      shape: const RoundedRectangleBorder(
        side: StitchTokens.popupBorder,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(StitchTokens.radiusXl),
        ),
      ),
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          24,
          24,
          MediaQuery.viewInsetsOf(sheetContext).bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LocalizedText(AppText.customPortion, style: StitchTokens.titleLg),
            const SizedBox(height: 16),
            TextField(
              controller: input,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: appLabel(context, AppText.uiLabelc23bdf1aff4d),
                suffixText: 'g',
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: FilledButton(
                onPressed: () {
                  final value = int.tryParse(input.text);
                  if (value != null && value >= 1 && value <= 2000) {
                    Navigator.pop(sheetContext, value);
                  }
                },
                style: FilledButton.styleFrom(
                  backgroundColor: StitchTokens.primaryContainer,
                  foregroundColor: StitchTokens.onPrimaryContainer,
                  shape: const StadiumBorder(),
                ),
                child: const LocalizedText(AppText.applyPortion),
              ),
            ),
          ],
        ),
      ),
    );
    input.dispose();
    if (grams != null && mounted) _setGrams(grams);
  }
}

// ──— "Looking up" card ────────────────────────────────────────────────—

class _BarcodeReticlePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = StitchTokens.emberOrange
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    const length = 24.0;
    const radius = 8.0;

    void corner(Offset origin, double xDirection, double yDirection) {
      final path = Path()
        ..moveTo(origin.dx, origin.dy + yDirection * length)
        ..lineTo(origin.dx, origin.dy + yDirection * radius)
        ..lineTo(origin.dx + xDirection * radius, origin.dy)
        ..lineTo(origin.dx + xDirection * length, origin.dy);
      canvas.drawPath(path, paint);
    }

    corner(Offset.zero, 1, 1);
    corner(Offset(size.width, 0), -1, 1);
    corner(Offset(0, size.height), 1, -1);
    corner(Offset(size.width, size.height), -1, -1);
  }

  @override
  bool shouldRepaint(covariant _BarcodeReticlePainter oldDelegate) => false;
}

/// Lands with the same short overshoot as a dish chip on the photo scan, so
/// a barcode catch feels like the same gesture in both scanners.
class _LookupCard extends StatelessWidget {
  final String code;
  const _LookupCard({required this.code});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutBack,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.scale(scale: 0.86 + 0.14 * t, child: child),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.78),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: StitchTokens.emberOrange.withValues(alpha: 0.9),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: StitchTokens.emberOrange.withValues(alpha: 0.35),
              blurRadius: 20,
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            const SizedBox(width: 14),
            Flexible(
              child: LocalizedPhrase(
                AppPhrase.uiPhrasefe6d1aea6c87,
                [code.toString()],
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
