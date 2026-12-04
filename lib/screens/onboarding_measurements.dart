part of 'onboarding_screen.dart';

class _DialPicker extends StatefulWidget {
  final int currentIndex;
  final int itemCount;
  final ValueChanged<int> onSelected;
  final String Function(int) labelBuilder;

  const _DialPicker({
    super.key,
    required this.currentIndex,
    required this.itemCount,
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

  @override
  Widget build(BuildContext context) {
    final rowHeight = MediaQuery.textScalerOf(context).scale(24) + 12;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: StitchTokens.surfaceContainerLow,
        borderRadius: StitchTokens.borderXl,
      ),
      child: Padding(
        padding: const EdgeInsets.all(StitchTokens.gutterMd),
        child: SizedBox(
          height: rowHeight * 5,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Align(
                child: SizedBox(
                  height: rowHeight,
                  width: double.infinity,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: StitchTokens.surfaceContainerHigh,
                      borderRadius: StitchTokens.borderLg,
                      border: Border.all(
                        color: StitchTokens.emberOrange.withValues(alpha: .5),
                      ),
                    ),
                  ),
                ),
              ),
              ListWheelScrollView.useDelegate(
                controller: _scrollController,
                itemExtent: rowHeight,
                diameterRatio: 100,
                perspective: .0001,
                physics: const FixedExtentScrollPhysics(),
                onSelectedItemChanged: (index) {
                  if (index == _selectedIndex) return;
                  unawaited(HapticFeedback.selectionClick());
                  setState(() {
                    _userScrolling = true;
                    _selectedIndex = index;
                  });
                  widget.onSelected(index);
                  Future.delayed(const Duration(milliseconds: 100), () {
                    if (mounted) _userScrolling = false;
                  });
                },
                childDelegate: ListWheelChildBuilderDelegate(
                  childCount: widget.itemCount,
                  builder: (context, index) {
                    final selected = index == _selectedIndex;
                    return Semantics(
                      selected: selected,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _scrollController.animateToItem(
                          index,
                          duration: const Duration(milliseconds: 180),
                          curve: Curves.easeOutCubic,
                        ),
                        child: Center(
                          child: Text(
                            widget.labelBuilder(index),
                            style: selected
                                ? StitchTokens.headlineMd.copyWith(
                                    fontFamily: StitchTokens.fontDisplay,
                                    color: StitchTokens.emberOrange,
                                  )
                                : StitchTokens.numberSm.copyWith(
                                    color: StitchTokens.onSurfaceVariant,
                                  ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
