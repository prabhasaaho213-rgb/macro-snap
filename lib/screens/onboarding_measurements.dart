part of 'onboarding_screen.dart';

extension _OnboardingMeasurements on _OnboardingScreenState {
  Widget _buildDialPage<T>({
    required String title,
    required T value,
    required String display,
    required String unit,
    required T min,
    required T max,
    required int step,
    required ValueChanged<T> onChanged,
    required Color textColor,
    required Color subText,
    required bool isDark,
    bool isDouble = false,
  }) {
    final itemCount = ((max as dynamic) - (min as dynamic)) ~/ step + 1;
    final currentIndex = isDouble
        ? ((value as double) - (min as double)) ~/ step
        : ((value as int) - (min as int)) ~/ step;

    return _animateIn(
      _buildQuestion(
        title,
        textColor,
        Column(
          children: [
            // Glowing number display
            _GlowingNumber(text: display),
            const SizedBox(height: 4),
            Text(unit, style: TextStyle(fontSize: 16, color: subText)),
            const SizedBox(height: 24),
            // Cal AI-style scroll dial
            _DialPicker(
              currentIndex: currentIndex.clamp(0, itemCount - 1).toInt(),
              itemCount: itemCount,
              isDark: isDark,
              onSelected: (index) {
                HapticFeedback.mediumImpact();
                if (isDouble) {
                  onChanged((min as double) + index * step as T);
                } else {
                  onChanged((min as int) + index * step as T);
                }
              },
              labelBuilder: (index) {
                final val = isDouble
                    ? ((min as double) + index * step).toStringAsFixed(1)
                    : '${(min as int) + index * step}';
                return val;
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWeightDial(Color textColor, Color subText, bool isDark) {
    final minW = _isKg ? 30.0 : 66.0;
    final maxW = _isKg ? 200.0 : 440.0;
    const step = 1.0;
    // _weight is kilograms; the dial works in whatever unit is on screen.
    final display = _isKg ? _weight : _weight / 0.453592;
    // Inclusive range: without the + 1 the stated maximum (200 kg / 440 lb)
    // was unreachable and the last item read 199.
    final itemCount = ((maxW - minW) / step).round() + 1;
    final currentIndex = ((display - minW) / step).round().clamp(
      0,
      itemCount - 1,
    );

    return _animateIn(
      _buildQuestion(
        'What is your weight?',
        textColor,
        Column(
          children: [
            // Unit toggle with glow
            GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                _editDraft(() => _isKg = !_isKg);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: MacroSnapTheme.neonGreen.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: MacroSnapTheme.neonGreen.withValues(alpha: 0.3),
                    width: 1,
                  ),
                ),
                child: Text(
                  _isKg ? 'kg' : 'lbs',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: MacroSnapTheme.accentText(
                      context,
                      MacroSnapTheme.neonGreen,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            _GlowingNumber(text: display.toStringAsFixed(1)),
            const SizedBox(height: 4),
            Text(
              _isKg ? 'kilograms' : 'pounds',
              style: TextStyle(fontSize: 16, color: subText),
            ),
            const SizedBox(height: 24),
            _DialPicker(
              currentIndex: currentIndex,
              itemCount: itemCount,
              isDark: isDark,
              onSelected: (index) {
                HapticFeedback.mediumImpact();
                final shown = minW + index * step;
                // Store kilograms: the unit toggle then only changes what is
                // displayed, so BMI and the saved profile stay correct.
                _editDraft(() => _weight = _isKg ? shown : shown * 0.453592);
              },
              labelBuilder: (index) {
                final val = minW + index * step;
                return val.toStringAsFixed(1);
              },
            ),
          ],
        ),
      ),
    );
  }

  /// Keeps a height inside the range the height dial can display, expressed in
  /// [isCm] units (100–220 cm, or 48–84 inches).
  static double _clampDialHeight(double cm, bool isCm) {
    final minCm = isCm ? 100.0 : 48.0 * 2.54;
    final maxCm = isCm ? 220.0 : 84.0 * 2.54;
    if (cm < minCm) return minCm;
    if (cm > maxCm) return maxCm;
    return cm;
  }

  Widget _buildHeightDial(Color textColor, Color subText, bool isDark) {
    final minH = _isCm ? 100.0 : 48.0;
    final maxH = _isCm ? 220.0 : 84.0;
    const step = 1.0;
    // _height is centimetres; the dial works in whatever unit is on screen.
    final display = _isCm ? _height : _height / 2.54;
    // Inclusive range: 220 cm / 84 in used to be unreachable.
    final itemCount = ((maxH - minH) / step).round() + 1;
    final currentIndex = ((display - minH) / step).round().clamp(
      0,
      itemCount - 1,
    );

    return _animateIn(
      _buildQuestion(
        'What is your height?',
        textColor,
        Column(
          children: [
            // Unit toggle
            GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                _editDraft(() {
                  _isCm = !_isCm;
                  // The dial only offers 100–220 cm / 48–84 in. Someone at
                  // 105 cm who switched to inches saw the dial snap to 48 in
                  // (122 cm) while _height stayed at 105, and Next then saved
                  // a height that was not the one on screen.
                  _height = _clampDialHeight(_height, _isCm);
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: MacroSnapTheme.neonGreen.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: MacroSnapTheme.neonGreen.withValues(alpha: 0.3),
                    width: 1,
                  ),
                ),
                child: Text(
                  _isCm ? 'cm' : 'in',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: MacroSnapTheme.accentText(
                      context,
                      MacroSnapTheme.neonGreen,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            _GlowingNumber(text: display.toStringAsFixed(1)),
            const SizedBox(height: 4),
            Text(
              _isCm ? 'centimeters' : 'inches',
              style: TextStyle(fontSize: 16, color: subText),
            ),
            const SizedBox(height: 24),
            _DialPicker(
              currentIndex: currentIndex,
              itemCount: itemCount,
              isDark: isDark,
              onSelected: (index) {
                HapticFeedback.mediumImpact();
                final shown = minH + index * step;
                // Store centimetres; only the label converts.
                _editDraft(() => _height = _isCm ? shown : shown * 2.54);
              },
              labelBuilder: (index) {
                final val = minH + index * step;
                return _isCm ? '${val.round()}' : val.toStringAsFixed(1);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _GlowingNumber extends StatelessWidget {
  final String text;
  const _GlowingNumber({required this.text});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey(text),
      tween: Tween(begin: 0.85, end: 1.0),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutBack,
      builder: (_, scale, child) {
        return Transform.scale(scale: scale, child: child);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(
            colors: [
              MacroSnapTheme.neonGreen.withValues(alpha: 0.08),
              MacroSnapTheme.neonGreen.withValues(alpha: 0.15),
              MacroSnapTheme.neonGreen.withValues(alpha: 0.08),
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: MacroSnapTheme.neonGreen.withValues(alpha: 0.2),
              blurRadius: 30,
              spreadRadius: 5,
            ),
          ],
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 64,
            fontWeight: FontWeight.w900,
            color: MacroSnapTheme.accentText(context, MacroSnapTheme.neonGreen),
            letterSpacing: -1,
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
//  Cal AI-style circular scroll dial picker
// ═══════════════════════════════════════════════════════════════════

class _DialPicker extends StatefulWidget {
  final int currentIndex;
  final int itemCount;
  final bool isDark;
  final ValueChanged<int> onSelected;
  final String Function(int) labelBuilder;

  const _DialPicker({
    required this.currentIndex,
    required this.itemCount,
    required this.isDark,
    required this.onSelected,
    required this.labelBuilder,
  });

  @override
  State<_DialPicker> createState() => _DialPickerState();
}

class _DialPickerState extends State<_DialPicker> {
  late FixedExtentScrollController _scrollController;
  late int _selectedIndex;
  bool _userScrolling = false;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.currentIndex;
    _scrollController = FixedExtentScrollController(
      initialItem: widget.currentIndex,
    );
  }

  @override
  void didUpdateWidget(covariant _DialPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Only animate when parent changes currentIndex EXTERNALLY
    // (e.g. unit toggle). Skip if user is scrolling — it fights the gesture.
    if (oldWidget.currentIndex != widget.currentIndex &&
        !_userScrolling &&
        widget.currentIndex != _selectedIndex) {
      _selectedIndex = widget.currentIndex;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _scrollController.animateToItem(
            widget.currentIndex,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  double _getItemExtent() => 56.0;

  @override
  Widget build(BuildContext context) {
    final neonGreen = MacroSnapTheme.neonGreen;

    return SizedBox(
      height: 320,
      child: ListWheelScrollView.useDelegate(
        controller: _scrollController,
        itemExtent: _getItemExtent(),
        perspective: 0.004,
        diameterRatio: 2.5,
        squeeze: 1.0,
        physics: const FixedExtentScrollPhysics(),
        onSelectedItemChanged: (index) {
          if (index != _selectedIndex) {
            HapticFeedback.mediumImpact();
            setState(() {
              _userScrolling = true;
              _selectedIndex = index;
            });
            widget.onSelected(index);
            // Reset flag after parent rebuild settles
            Future.delayed(const Duration(milliseconds: 100), () {
              if (mounted) setState(() => _userScrolling = false);
            });
          }
        },
        childDelegate: ListWheelChildBuilderDelegate(
          childCount: widget.itemCount,
          builder: (context, index) {
            final distance = (index - _selectedIndex).abs().toDouble().clamp(
              0.0,
              3.0,
            );
            final scale = (1.0 - (distance * 0.08));
            final isSelected = index == _selectedIndex;
            final label = widget.labelBuilder(index);

            return GestureDetector(
              onTap: () {
                HapticFeedback.mediumImpact();
                _scrollController.animateToItem(
                  index,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                );
              },
              child: Center(
                child: AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 200),
                  style: TextStyle(
                    fontSize: isSelected ? 24 : 18,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                    color: MacroSnapTheme.accentText(
                      context,
                      isSelected
                          ? neonGreen
                          : (widget.isDark ? Colors.white54 : Colors.black38),
                    ),
                  ),
                  child: Transform.scale(scale: scale, child: Text(label)),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
