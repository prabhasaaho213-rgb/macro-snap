import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/haptics.dart';
import 'decorative_animation_gate.dart';
import '../ui/stitch/stitch_tokens.dart';

/// A slide or tap control that opens the checkout confirmation flow.
/// The animation never initiates a payment by itself.
class GlowSubscribeSlider extends StatefulWidget {
  const GlowSubscribeSlider({
    super.key,
    required this.label,
    required this.onConfirm,
  });

  final String label;
  final VoidCallback? onConfirm;

  @override
  State<GlowSubscribeSlider> createState() => _GlowSubscribeSliderState();
}

class _GlowSubscribeSliderState extends State<GlowSubscribeSlider>
    with TickerProviderStateMixin {
  late final AnimationController _progress = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );
  late final AnimationController _shine = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  );
  bool _dragging = false;
  bool _confirming = false;
  bool _reduceMotion = false;
  bool _focused = false;
  late final _gate = DecorativeAnimationGate((_) => _updateShine());

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _gate.update(context);
    _updateShine();
  }

  @override
  void didUpdateWidget(covariant GlowSubscribeSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateShine();
  }

  void _updateShine() {
    if (widget.onConfirm != null && !_reduceMotion && _gate.enabled) {
      if (!_shine.isAnimating) _shine.repeat();
    } else {
      _shine.stop();
      _shine.value = 0;
    }
  }

  Future<void> _confirm() async {
    final callback = widget.onConfirm;
    if (callback == null || _confirming) return;
    _confirming = true;
    _dragging = false;
    if (_reduceMotion) {
      _progress.value = 1;
    } else {
      await _progress.animateTo(
        1,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
      );
    }
    if (!mounted) return;
    unawaited(Haptics.light());
    if (widget.onConfirm != null) callback();
    _progress.value = 0;
    _confirming = false;
  }

  void _reset() {
    if (_reduceMotion) {
      _progress.value = 0;
    } else {
      _progress.animateTo(0, curve: Curves.easeOutCubic);
    }
  }

  @override
  void dispose() {
    _gate.dispose();
    _progress.dispose();
    _shine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final enabled = widget.onConfirm != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      onTap: enabled ? _confirm : null,
      excludeSemantics: true,
      child: FocusableActionDetector(
        enabled: enabled,
        onShowFocusHighlight: (focused) => setState(() => _focused = focused),
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              unawaited(_confirm());
              return null;
            },
          ),
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            final travel = (constraints.maxWidth - 50).clamp(
              1.0,
              double.infinity,
            );
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: enabled ? _confirm : null,
              onHorizontalDragStart: enabled
                  ? (_) {
                      if (_confirming) return;
                      _progress.stop();
                      _dragging = true;
                      unawaited(Haptics.tap());
                    }
                  : null,
              onHorizontalDragUpdate: enabled
                  ? (details) {
                      if (!_dragging || _confirming) return;
                      final delta =
                          (details.primaryDelta ?? 0) * (rtl ? -1 : 1);
                      _progress.value = (_progress.value + delta / travel)
                          .clamp(0.0, 1.0);
                    }
                  : null,
              onHorizontalDragEnd: enabled
                  ? (_) {
                      if (!_dragging) return;
                      _dragging = false;
                      if (_progress.value >= .86) {
                        unawaited(_confirm());
                      } else {
                        _reset();
                      }
                    }
                  : null,
              onHorizontalDragCancel: enabled
                  ? () {
                      _dragging = false;
                      _reset();
                    }
                  : null,
              child: RepaintBoundary(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(32),
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_progress, _shine]),
                    builder: (context, _) {
                      final p = _progress.value;
                      return Stack(
                        children: [
                          Positioned.fill(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: StitchTokens.surfaceContainer,
                                borderRadius: BorderRadius.circular(32),
                                border: Border.all(
                                  color: _focused
                                      ? StitchTokens.primary
                                      : enabled
                                      ? const Color(0xFFA94820)
                                      : StitchTokens.outlineVariant,
                                  width: _focused ? 2 : 1,
                                ),
                              ),
                            ),
                          ),
                          if (p > 0)
                            Positioned.fill(
                              child: Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: FractionallySizedBox(
                                  widthFactor: p,
                                  heightFactor: 1,
                                  child: const DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          Color(0xFF7E2A0E),
                                          Color(0xFFE45215),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          if (enabled && !_reduceMotion && !_dragging)
                            PositionedDirectional(
                              start:
                                  _shine.value * (constraints.maxWidth + 100) -
                                  100,
                              top: -18,
                              bottom: -18,
                              width: 80,
                              child: IgnorePointer(
                                child: Transform.rotate(
                                  angle: .35,
                                  child: const DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          Colors.transparent,
                                          Color(0x24FFFFFF),
                                          Colors.transparent,
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 54),
                            child: Padding(
                              padding: const EdgeInsetsDirectional.fromSTEB(
                                54,
                                12,
                                16,
                                12,
                              ),
                              child: Center(
                                child: Text(
                                  widget.label,
                                  textAlign: TextAlign.center,
                                  style: StitchTokens.labelLg.copyWith(
                                    color: enabled
                                        ? StitchTokens.primary
                                        : StitchTokens.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned.fill(
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: Align(
                                alignment: AlignmentDirectional(-1 + 2 * p, 0),
                                child: Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: enabled
                                        ? StitchTokens.primaryContainer
                                        : StitchTokens.surfaceContainerHighest,
                                    boxShadow: enabled
                                        ? const [
                                            BoxShadow(
                                              color: Color(0x66FF6B2B),
                                              blurRadius: 14,
                                            ),
                                          ]
                                        : null,
                                  ),
                                  child: Icon(
                                    rtl
                                        ? Icons.arrow_back_rounded
                                        : Icons.arrow_forward_rounded,
                                    color: enabled
                                        ? StitchTokens.onPrimaryContainer
                                        : StitchTokens.onSurfaceVariant,
                                    size: 22,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
