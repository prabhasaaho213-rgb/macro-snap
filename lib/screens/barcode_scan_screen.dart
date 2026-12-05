import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../core/theme.dart';
import '../ui/stitch/stitch_tokens.dart';
import '../ui/stitch/stitch_widgets.dart';
import '../models/meal_record.dart';
import '../services/barcode_db.dart';
import '../services/barcode_lookup.dart';
import '../services/meal_store.dart';
import '../widgets/animations.dart';
import '../widgets/gradient_button.dart';
import '../widgets/scan_overlay.dart';
import 'manual_barcode_entry_screen.dart';

/// Turns a barcode product plus a portion into the meal that gets logged.
///
/// Barcode nutrition is always per 100 g, so everything is scaled by the eaten
/// weight — logging the raw per-100 g numbers was wrong for every packet that
/// is not eaten a whole 100 g at a time. Pure, so the arithmetic is testable
/// without a camera.
MealRecord mealFromBarcode(BarcodeFood food, int grams, {DateTime? now}) {
  final ratio = grams / 100.0;
  return MealRecord(
    id: 'barcode_${(now ?? DateTime.now()).millisecondsSinceEpoch}',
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
  const BarcodeScanScreen({super.key});

  @override
  State<BarcodeScanScreen> createState() => _BarcodeScanScreenState();
}

class _BarcodeScanScreenState extends State<BarcodeScanScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final _camera = MobileScannerController();
  BarcodeFood? _found;
  bool _scanning = true;

  /// The same Lens-style sweep the photo scanner uses: one direction, faded at
  /// both ends. Runs while the camera is looking for a code.
  late final AnimationController _sweep;

  /// The green wash when a code is caught. 1 = spent (no wash), 0 = fresh.
  late final AnimationController _flash;

  bool _reduceMotion = false;

  /// Set while a barcode is being resolved. Also stops the scanner for that
  /// moment, so one package does not fire five lookups and five dialogs.
  bool _lookingUp = false;
  String? _pendingCode;

  /// How many grams were eaten. Barcode nutrition is per 100 g, but a packet
  /// is never eaten a full 100 g at a time — without this the meal was logged
  /// as exactly 100 g every single scan, with no way to correct it.
  final TextEditingController _gramsCtrl = TextEditingController(text: '100');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sweep = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    _flash = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
      value: 1,
    );
    _sweep.repeat();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _syncSweep();
  }

  /// The sweep only runs while the camera is actually looking for a code, and
  /// parks mid-frame when the OS asks for reduced motion.
  void _syncSweep() {
    if (_reduceMotion) {
      _sweep.stop();
      _sweep.value = 0.5;
      return;
    }
    if (_scanning && !_sweep.isAnimating) _sweep.repeat();
    if (!_scanning && _sweep.isAnimating) _sweep.stop();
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
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_camera.dispose());
    _sweep.dispose();
    _flash.dispose();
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
    _resolve(code.trim());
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
    _syncSweep();
    // The catch: the frame washes green once, then fades — the same beat as a
    // dish chip landing on the photo scan.
    _flash.forward(from: 0);
    unawaited(HapticFeedback.mediumImpact());

    final food = await BarcodeService.lookup(code);
    if (!mounted) return;

    if (food != null) {
      unawaited(HapticFeedback.heavyImpact());
      setState(() {
        _found = food;
        _lookingUp = false;
      });
      return;
    }

    setState(() => _lookingUp = false);
    final manual = await Navigator.push<BarcodeFood>(
      context,
      habitFlowRoute<BarcodeFood>(ManualBarcodeEntryScreen(barcode: code)),
    );
    if (!mounted) return;
    setState(() {
      _found = manual;
      // Cancel means "scan something else", not a dead end.
      _scanning = manual == null;
      _pendingCode = null;
    });
    _syncSweep();
  }

  Future<void> _log() async {
    final food = _found;
    if (food == null) return;
    final grams = _gramsOrNull;
    if (grams == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter how many grams you ate (1–2000)'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    unawaited(MealStore.instance.add(mealFromBarcode(food, grams)));
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Scan Barcode',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: isDark ? Colors.white : const Color(0xFF1A1A1A),
          ),
        ),
        actions: [
          if (_found == null)
            ValueListenableBuilder(
              valueListenable: _camera,
              builder: (context, state, _) {
                final on = state.torchState == TorchState.on;
                return IconButton(
                  tooltip: on ? 'Turn flash off' : 'Turn flash on',
                  icon: Icon(
                    on ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                  ),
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
      body: _found != null ? _buildResult(isDark) : _buildScanner(isDark),
    );
  }

  Widget _buildScanner(bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: ClipRRect(
        borderRadius: StitchTokens.borderXl,
        child: Stack(
          fit: StackFit.expand,
          children: [
            MobileScanner(
              controller: _camera,
              onDetect: _onDetect,
              // A refused camera used to be a silent black rectangle: no message,
              // and manual entry was reachable only AFTER a failed scan, so there
              // was no way into the screen at all.
              errorBuilder: (context, error, child) => _buildCameraError(),
            ),
            Positioned(
              bottom: 28,
              left: 20,
              right: 20,
              child: OutlinedButton.icon(
                onPressed: _enterManually,
                icon: const Icon(Icons.keyboard_rounded, size: 18),
                label: const Text('Enter it manually'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.45)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
            Center(child: _buildFrame()),
            if (_lookingUp)
              Positioned.fill(
                child: ColoredBox(
                  color: Colors.black.withValues(alpha: 0.5),
                  child: Center(
                    child: _LookupCard(code: _pendingCode ?? 'barcode'),
                  ),
                ),
              ),
            Positioned(
              bottom: 96,
              left: 0,
              right: 0,
              child: Text(
                'Point camera at barcode',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  shadows: [
                    Shadow(
                      blurRadius: 10,
                      color: Colors.black.withValues(alpha: 0.5),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The viewfinder. Same chrome as the photo scan: a thin green frame, white
  /// breathing brackets and a Lens-style sweep, plus a one-shot green wash when
  /// a code is caught.
  Widget _buildFrame() {
    final green = MacroSnapTheme.neonGreen;
    return SizedBox(
      width: 250,
      height: 250,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: green.withValues(alpha: _scanning ? 0.55 : 0.9),
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: green.withValues(alpha: _scanning ? 0.18 : 0.32),
                  blurRadius: 26,
                ),
              ],
            ),
          ),
          RepaintBoundary(
            child: CustomPaint(
              painter: ScanOverlayPainter(
                sweep: _sweep,
                color: green,
                revealing: !_scanning,
                // A live preview is not a photo: no vignette inside the frame.
                vignette: false,
              ),
            ),
          ),
          Center(
            child: Icon(
              Icons.qr_code_scanner_rounded,
              size: 80,
              color: Colors.white.withValues(alpha: _scanning ? 0.16 : 0.3),
            ),
          ),
          AnimatedBuilder(
            animation: _flash,
            builder: (context, _) {
              final wash = (1 - _flash.value) * 0.35;
              if (wash <= 0.001) return const SizedBox.shrink();
              return DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: green.withValues(alpha: wash),
                ),
              );
            },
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
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.no_photography_rounded, size: 44, color: Colors.white),
            SizedBox(height: 14),
            Text(
              'The camera is not available',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: 8),
            Text(
              'Allow camera access in Settings to scan a barcode, or use the '
              'button below to type the label numbers instead.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white70,
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Manual entry without a scan, for a refused camera or a label with no
  /// readable barcode.
  Future<void> _enterManually() async {
    setState(() => _scanning = false);
    _syncSweep();
    final manual = await Navigator.push<BarcodeFood>(
      context,
      habitFlowRoute<BarcodeFood>(const ManualBarcodeEntryScreen(barcode: '')),
    );
    if (!mounted) return;
    setState(() {
      _found = manual;
      // Cancel means "back to scanning", not a dead end.
      _scanning = manual == null;
    });
    _syncSweep();
  }

  Widget _buildResult(bool isDark) {
    final f = _found!;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          StitchSurface.hero(
            child: Column(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: MacroSnapTheme.neonGreen.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Icon(
                    Icons.check_circle_rounded,
                    color: MacroSnapTheme.neonGreen,
                    size: 36,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  f.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : const Color(0xFF1A1A1A),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  f.brand,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: MacroSnapTheme.textTertiary(context),
                  ),
                ),
                const Divider(height: 32),
                _amountEditor(isDark),
                const Divider(height: 32),
                _row(
                  'Calories',
                  '${(f.caloriesPer100g * _ratio).round()} kcal',
                  MacroSnapTheme.macroCalories,
                  isDark,
                ),
                _row(
                  'Protein',
                  '${(f.proteinPer100g * _ratio).toStringAsFixed(1)}g',
                  MacroSnapTheme.macroProtein,
                  isDark,
                ),
                _row(
                  'Carbs',
                  '${(f.carbsPer100g * _ratio).toStringAsFixed(1)}g',
                  MacroSnapTheme.macroCalories,
                  isDark,
                ),
                _row(
                  'Fats',
                  '${(f.fatsPer100g * _ratio).toStringAsFixed(1)}g',
                  MacroSnapTheme.macroFats,
                  isDark,
                ),
                if (f.fiberPer100g > 0)
                  _row(
                    'Fiber',
                    '${(f.fiberPer100g * _ratio).toStringAsFixed(1)}g',
                    MacroSnapTheme.greenText(context),
                    isDark,
                  ),
                if (f.sugarPer100g > 0)
                  _row(
                    'Sugar',
                    '${(f.sugarPer100g * _ratio).toStringAsFixed(1)}g',
                    const Color(0xFFDB2777),
                    isDark,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: GradientButton(
                  label:
                      'Log ${_grams}g · ${(f.caloriesPer100g * _ratio).round()} kcal',
                  onPressed: _gramsOrNull == null ? null : _log,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: () {
                    setState(() {
                      _found = null;
                      _scanning = true;
                      _gramsCtrl.text = '100';
                    });
                    _syncSweep();
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: isDark
                        ? MacroSnapTheme.cardDark
                        : const Color(0xFFCBD5E1),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: Text(
                    'Scan Again',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: MacroSnapTheme.textPrimaryMuted(context),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// The portion picker. A typable grams box plus the usual packet sizes, so
  /// "I ate 30 g of this" is one tap — or a typed number for anything else.
  Widget _amountEditor(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Amount eaten',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: MacroSnapTheme.textPrimaryMuted(context),
              ),
            ),
            const Spacer(),
            SizedBox(
              width: 96,
              child: TextField(
                controller: _gramsCtrl,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'grams',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final grams in const [100, 200, 250])
              ChoiceChip(
                label: Text(
                  '${grams}g',
                  style: TextStyle(
                    fontSize: 12,
                    color: _grams == grams
                        ? Theme.of(context).colorScheme.onPrimaryContainer
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                selected: _grams == grams,
                onSelected: (_) => _setGrams(grams),
                showCheckmark: false,
                selectedColor: Theme.of(context).colorScheme.primaryContainer,
                backgroundColor: Theme.of(
                  context,
                ).colorScheme.surfaceContainerLow,
                side: BorderSide.none,
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          _gramsOrNull == null
              ? 'Enter the amount you ate — label values are per 100 g'
              : 'Label values are per 100 g — the numbers below are for $_grams g',
          style: TextStyle(
            fontSize: 11.5,
            color: MacroSnapTheme.textTertiary(context),
          ),
        ),
      ],
    );
  }

  Widget _row(String label, String value, Color color, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 12),
          Text(
            label,
            style: TextStyle(
              fontSize: 14,
              color: MacroSnapTheme.textPrimaryMuted(context),
            ),
          ),
          const Spacer(),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : const Color(0xFF1A1A1A),
            ),
          ),
        ],
      ),
    );
  }
}

// ──— "Looking up" card ────────────────────────────────────────────────—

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
            color: MacroSnapTheme.neonGreen.withValues(alpha: 0.9),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: MacroSnapTheme.neonGreen.withValues(alpha: 0.35),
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
              child: Text(
                'Looking up $code',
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
