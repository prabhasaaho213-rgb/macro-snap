import 'localized_text.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../core/haptics.dart';
import '../ui/stitch/stitch_tokens.dart';
import '../ui/stitch/stitch_widgets.dart';

/// Stitch's four quick water goals, with the existing 1–20 glass custom range.
Future<int?> showWaterGoalPicker(BuildContext context, {required int initial}) {
  return showModalBottomSheet<int>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: StitchTokens.surfaceContainerLowest,
    builder: (_) => _WaterGoalPicker(initial: initial),
  );
}

class _WaterGoalPicker extends StatefulWidget {
  const _WaterGoalPicker({required this.initial});

  final int initial;

  @override
  State<_WaterGoalPicker> createState() => _WaterGoalPickerState();
}

class _WaterGoalPickerState extends State<_WaterGoalPicker> {
  late int _draft = widget.initial.clamp(1, 20);
  late bool _custom = !const [6, 8, 10, 12].contains(_draft);

  void _choose(int glasses) {
    unawaited(Haptics.tap());
    Navigator.pop(context, glasses);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: StitchTokens.cardDecoration(
            color: StitchTokens.surfaceContainer,
            borderRadius: StitchTokens.borderXl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.water_drop_rounded,
                    color: StitchTokens.secondary,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: LocalizedText(AppText.uiWaterGoal, style: StitchTokens.headlineMd),
                  ),
                  LocalizedText(AppText.habits,
                    style: StitchTokens.labelSm.copyWith(
                      color: StitchTokens.secondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              for (final row in const [
                [6, 8],
                [10, 12],
              ]) ...[
                Row(
                  children: [
                    for (final glasses in row) ...[
                      Expanded(child: _option(glasses)),
                      if (glasses == row.first) const SizedBox(width: 8),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
              ],
              if (!_custom)
                TextButton(
                  onPressed: () {
                    unawaited(Haptics.tap());
                    setState(() => _custom = true);
                  },
                  child: const LocalizedText(AppText.uiCustomAmount),
                )
              else ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      tooltip: appLabel(context, AppText.uiLabelc43553bab613),
                      onPressed: _draft > 1 ? () => _step(-1) : null,
                      icon: const Icon(Icons.remove_rounded),
                    ),
                    Text(
                      '$_draft glass${_draft == 1 ? '' : 'es'}',
                      style: StitchTokens.monoLg,
                    ),
                    IconButton(
                      tooltip: appLabel(context, AppText.uiLabel0c1130763027),
                      onPressed: _draft < 20 ? () => _step(1) : null,
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ],
                ),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => _choose(_draft),
                    style: FilledButton.styleFrom(shape: const StadiumBorder()),
                    child: const LocalizedText(AppText.uiSaveGoal),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _step(int delta) {
    unawaited(Haptics.tap());
    setState(() => _draft += delta);
  }

  Widget _option(int glasses) {
    final selected = _draft == glasses;
    return StitchCardMaterial(
      color: StitchTokens.cardSurface,
      shape: RoundedRectangleBorder(
        borderRadius: StitchTokens.borderLg,
        side: selected
            ? const BorderSide(color: StitchTokens.secondary, width: 2)
            : BorderSide.none,
      ),
      child: InkWell(
        onTap: () => _choose(glasses),
        borderRadius: StitchTokens.borderLg,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$glasses glasses',
                style: StitchTokens.monoLg.copyWith(
                  color: selected
                      ? StitchTokens.secondary
                      : StitchTokens.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${(glasses * 0.25).toStringAsFixed(1)} L/day',
                style: StitchTokens.labelSm.copyWith(
                  color: StitchTokens.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
