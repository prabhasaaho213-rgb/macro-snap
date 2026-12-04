import 'package:flutter/material.dart';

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
  late int _hour = widget.initial.hourOfPeriod;
  late int _minute = widget.initial.minute;
  late bool _pm = widget.initial.period == DayPeriod.pm;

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
                  child: Text('Reminder time', style: StitchTokens.headlineMd),
                ),
                Text(
                  'Daily',
                  style: StitchTokens.numberSm.copyWith(
                    color: scheme.secondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: StitchTokens.borderXl,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _stepper(
                        'hour',
                        _hour,
                        12,
                        (value) => _hour = value,
                      ),
                    ),
                    const Text(':', style: StitchTokens.displayLgMobile),
                    Expanded(
                      child: _stepper(
                        'minute',
                        _minute,
                        60,
                        (value) => _minute = value,
                      ),
                    ),
                    Column(
                      children: [
                        for (final pm in [false, true])
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Semantics(
                              selected: _pm == pm,
                              child: FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: _pm == pm
                                      ? scheme.primaryContainer
                                      : scheme.surfaceContainer,
                                  foregroundColor: _pm == pm
                                      ? scheme.onPrimaryContainer
                                      : scheme.onSurfaceVariant,
                                  shape: const RoundedRectangleBorder(
                                    borderRadius: StitchTokens.borderMd,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                ),
                                onPressed: () => setState(() => _pm = pm),
                                child: Text(pm ? 'PM' : 'AM'),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonal(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: scheme.primaryContainer,
                      foregroundColor: scheme.onPrimaryContainer,
                    ),
                    onPressed: () {
                      Haptics.light();
                      Navigator.pop(
                        context,
                        TimeOfDay(
                          hour: _hour + (_pm ? 12 : 0),
                          minute: _minute,
                        ),
                      );
                    },
                    child: const Text('Set time'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepper(
    String unit,
    int value,
    int modulus,
    ValueChanged<int> change,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        for (final delta in [1, 0, -1])
          if (delta == 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                borderRadius: StitchTokens.borderLg,
              ),
              child: Text(
                (unit == 'hour' && value == 0 ? 12 : value).toString().padLeft(
                  2,
                  '0',
                ),
                style: StitchTokens.displayLgMobile,
              ),
            )
          else
            IconButton(
              tooltip: '${delta > 0 ? 'Increase' : 'Decrease'} $unit',
              onPressed: () {
                setState(() => change((value + delta) % modulus));
                Haptics.tap();
              },
              icon: Icon(
                delta > 0 ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
              ),
            ),
      ],
    );
  }
}
