import 'localized_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;

import '../core/haptics.dart';
import '../ui/stitch/stitch_tokens.dart';

/// Returns the chosen daily reminder time, or null when dismissed.
Future<TimeOfDay?> showReminderTimePicker({
  required BuildContext context,
  required TimeOfDay initial,
}) {
  return showModalBottomSheet<TimeOfDay>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _ReminderTimeSheet(initial: initial),
  );
}

class _ReminderTimeSheet extends StatefulWidget {
  const _ReminderTimeSheet({required this.initial});

  final TimeOfDay initial;

  @override
  State<_ReminderTimeSheet> createState() => _ReminderTimeSheetState();
}

class _ReminderTimeSheetState extends State<_ReminderTimeSheet> {
  late int _hour;
  late int _minute;
  late bool _pm;
  double _hourDrag = 0;
  double _minuteDrag = 0;

  @override
  void initState() {
    super.initState();
    final hourOfPeriod = widget.initial.hourOfPeriod;
    _hour = hourOfPeriod == 0 ? 12 : hourOfPeriod;
    _minute = widget.initial.minute;
    _pm = widget.initial.period == DayPeriod.pm;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: scheme.outlineVariant,
                borderRadius: StitchTokens.borderSm,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Expanded(
                  child: LocalizedText(AppText.uiReminderTime, style: StitchTokens.headlineMd),
                ),
                LocalizedText(AppText.uiDaily,
                  style: StitchTokens.numberSm.copyWith(
                    color: scheme.secondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: StitchTokens.borderXl,
              ),
              child: SizedBox(
                height: 142,
                child: Row(
                  children: [
                    _numberControl(
                      label: appLabel(context, AppText.uiLabelf0063b808736),
                      value: _hourLabel(_hour),
                      next: _hourLabel(_hourBy(1)),
                      previous: _hourLabel(_hourBy(-1)),
                      onStep: _stepHour,
                      onDrag: (delta) => _dragNumber(delta, hour: true),
                    ),
                    const Padding(
                      padding: EdgeInsets.only(top: 18),
                      child: Text(':', style: StitchTokens.displayLgMobile),
                    ),
                    _numberControl(
                      label: appLabel(context, AppText.uiLabel4b78665bec78),
                      value: _minuteLabel(_minute),
                      next: _minuteLabel(_minute + 1),
                      previous: _minuteLabel(_minute - 1),
                      onStep: _stepMinute,
                      onDrag: (delta) => _dragNumber(delta, hour: false),
                    ),
                    const SizedBox(width: 12),
                    _periodControl(scheme),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonal(
                    onPressed: () {
                      Haptics.tap();
                      Navigator.pop(context);
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: StitchTokens.surfaceContainerHigh,
                      foregroundColor: StitchTokens.onSurface,
                      minimumSize: const Size.fromHeight(40),
                      shape: const StadiumBorder(),
                    ),
                    child: const LocalizedText(AppText.cancel),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: scheme.primaryContainer,
                      foregroundColor: scheme.onPrimaryContainer,
                      minimumSize: const Size.fromHeight(40),
                      shape: const StadiumBorder(),
                    ),
                    onPressed: () {
                      Haptics.light();
                      Navigator.pop(
                        context,
                        TimeOfDay(
                          hour: (_hour % 12) + (_pm ? 12 : 0),
                          minute: _minute,
                        ),
                      );
                    },
                    child: const LocalizedText(AppText.uiSetTime),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _numberControl({
    required String label,
    required String value,
    required String next,
    required String previous,
    required ValueChanged<int> onStep,
    required ValueChanged<double> onDrag,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Column(
        children: [
          Text(
            label,
            style: StitchTokens.labelSm.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          _stepArrow(
            tooltip: 'Increase $label',
            icon: Icons.keyboard_arrow_up_rounded,
            onTap: () => onStep(1),
          ),
          GestureDetector(
            onVerticalDragUpdate: (details) => onDrag(details.delta.dy),
            child: Container(
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                borderRadius: StitchTokens.borderMd,
              ),
              child: Semantics(
                label: 'Reminder $label',
                value: value,
                hint: 'Swipe up or down to change $label.',
                increasedValue: next,
                decreasedValue: previous,
                onIncrease: () => onStep(1),
                onDecrease: () => onStep(-1),
                customSemanticsActions: {
                  CustomSemanticsAction(label: 'Increase $label'): () =>
                      onStep(1),
                  CustomSemanticsAction(label: 'Decrease $label'): () =>
                      onStep(-1),
                },
                child: Text(
                  value,
                  style: StitchTokens.displayLgMobile.copyWith(
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ),
          ),
          _stepArrow(
            tooltip: 'Decrease $label',
            icon: Icons.keyboard_arrow_down_rounded,
            onTap: () => onStep(-1),
          ),
        ],
      ),
    );
  }

  Widget _periodControl(ColorScheme scheme) {
    return SizedBox(
      width: 76,
      child: Column(
        children: [
          LocalizedText(AppText.uiPeriod,
            style: StitchTokens.labelSm.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          for (final isPm in [false, true]) ...[
            Material(
              color: _pm == isPm
                  ? StitchTokens.primaryContainer
                  : Colors.transparent,
              borderRadius: StitchTokens.borderMd,
              child: InkWell(
                borderRadius: StitchTokens.borderMd,
                onTap: () {
                  if (_pm == isPm) return;
                  Haptics.tap();
                  setState(() => _pm = isPm);
                },
                child: SizedBox(
                  width: 44,
                  height: 28,
                  child: Center(
                    child: Text(
                      isPm ? 'PM' : 'AM',
                      style: StitchTokens.labelSm.copyWith(
                        color: _pm == isPm
                            ? StitchTokens.onPrimaryContainer
                            : StitchTokens.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (!isPm) const SizedBox(height: 4),
          ],
        ],
      ),
    );
  }

  Widget _stepArrow({
    required String tooltip,
    required IconData icon,
    required VoidCallback onTap,
  }) => Tooltip(
    message: tooltip,
    child: InkWell(
      onTap: onTap,
      borderRadius: StitchTokens.borderMd,
      child: SizedBox(
        width: 36,
        height: 24,
        child: Icon(icon, size: 18, color: StitchTokens.secondary),
      ),
    ),
  );

  void _stepHour(int delta) {
    Haptics.tap();
    setState(() => _hour = _hourBy(delta));
  }

  void _stepMinute(int delta) {
    Haptics.tap();
    setState(() => _minute = _wrappedIndex(_minute + delta, 60));
  }

  void _dragNumber(double delta, {required bool hour}) {
    if (hour) {
      _hourDrag += delta;
      if (_hourDrag.abs() < 12) return;
      final step = _hourDrag < 0 ? 1 : -1;
      _hourDrag = 0;
      _stepHour(step);
    } else {
      _minuteDrag += delta;
      if (_minuteDrag.abs() < 8) return;
      final step = _minuteDrag < 0 ? 1 : -1;
      _minuteDrag = 0;
      _stepMinute(step);
    }
  }

  String _hourLabel(int value) => value.toString().padLeft(2, '0');

  int _hourBy(int delta) => ((_hour - 1 + delta + 12) % 12) + 1;

  String _minuteLabel(int value) =>
      _wrappedIndex(value, 60).toString().padLeft(2, '0');

  int _wrappedIndex(int index, int length) =>
      (index % length + length) % length;
}
