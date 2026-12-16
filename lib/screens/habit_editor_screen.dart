import '../widgets/localized_text.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/save_feedback.dart';
import '../core/haptics.dart';
import '../models/habit.dart';
import '../services/habit_store.dart';
import '../ui/stitch/stitch_tokens.dart';
import '../widgets/reminder_time_picker.dart';

/// Native Create Habit screen corresponding to the Stitch create_habit export.
/// The same form is used for edits, with values committed only after Save.
class HabitEditorScreen extends StatefulWidget {
  const HabitEditorScreen({super.key, this.existing});

  final Habit? existing;

  @override
  State<HabitEditorScreen> createState() => _HabitEditorScreenState();
}

class _HabitEditorScreenState extends State<HabitEditorScreen> {
  static const _icons = <(String, String, IconData)>[
    ('💧', 'Water', Icons.water_drop_rounded),
    ('🏃', 'Run', Icons.directions_run_rounded),
    ('🍽️', 'Nutrition', Icons.restaurant_rounded),
    ('😴', 'Sleep', Icons.bedtime_rounded),
    ('🧘', 'Meditation', Icons.self_improvement_rounded),
    ('🥚', 'Fitness', Icons.fitness_center_rounded),
    ('📚', 'Book', Icons.menu_book_rounded),
    ('🎯', 'Target', Icons.track_changes_rounded),
    ('⚡', 'Bolt', Icons.bolt_rounded),
    ('❤️', 'Heart', Icons.favorite_rounded),
    ('☕', 'Coffee', Icons.local_cafe_rounded),
    ('✨', 'Sparkles', Icons.auto_awesome_rounded),
  ];
  static const _colors = <(String, int)>[
    ('Sky blue', 0xFF7BD0FF),
    ('Ember orange', 0xFFFF6B2B),
    ('Emerald', 0xFF34D399),
    ('Rose', 0xFFFB7185),
    ('Amber', 0xFFFBBF24),
    ('Peach', 0xFFFFB59A),
  ];

  late String _name;
  late String _emoji;
  late String _frequency;
  late int _color;
  late int _weeklyDay;
  late bool _reminderEnabled;
  late int _reminderHour;
  late int _reminderMinute;
  String? _nameError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final habit = widget.existing;
    _name = habit?.name ?? '';
    _emoji = habit?.emoji ?? '💧';
    _frequency = habit?.frequency ?? 'Daily';
    _color = habit?.colorValue ?? StitchTokens.secondary.toARGB32();
    _weeklyDay = habit?.weeklyDay ?? DateTime.now().weekday;
    _reminderEnabled = habit?.reminderEnabled ?? false;
    _reminderHour = habit?.reminderHour ?? 20;
    _reminderMinute = habit?.reminderMinute ?? 0;
  }

  String get _time {
    final hour = _reminderHour % 12 == 0 ? 12 : _reminderHour % 12;
    final period = _reminderHour >= 12 ? 'PM' : 'AM';
    return '$hour:${_reminderMinute.toString().padLeft(2, '0')} $period';
  }

  IconData get _selectedIcon {
    for (final option in _icons) {
      if (option.$1 == _emoji) return option.$3;
    }
    return Icons.auto_awesome_rounded;
  }

  Future<void> _pickReminderTime() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final picked = await showReminderTimePicker(
      context: context,
      initial: TimeOfDay(hour: _reminderHour, minute: _reminderMinute),
    );
    if (picked != null && mounted) {
      unawaited(Haptics.tap());
      setState(() {
        _reminderHour = picked.hour;
        _reminderMinute = picked.minute;
      });
    }
  }

  Future<void> _pasteEmoji() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text?.trim() ?? '';
      final match = RegExp(
        r'[\u{1F000}-\u{1FAFF}\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}]'
        r'[\u{1F000}-\u{1FAFF}\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}\u{FE0F}\u{200D}\u{1F3FB}-\u{1F3FF}]*',
        unicode: true,
      ).firstMatch(text);
      if (!mounted) return;
      final emoji = match?.group(0);
      if (emoji == null) {
        _notice('Copy an emoji first');
        return;
      }
      setState(() => _emoji = emoji);
      unawaited(Haptics.tap());
    } catch (_) {
      if (mounted) _notice('Could not read clipboard');
    }
  }

  void _notice(String message) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
  );

  Future<void> _save() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final name = _name.trim();
    if (name.isEmpty) {
      setState(() => _nameError = 'Give your mission a name');
      return;
    }
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final existing = widget.existing;
      if (existing == null) {
        await HabitStore.instance.add(
          Habit(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            name: name,
            emoji: _emoji,
            colorValue: _color,
            frequency: _frequency,
            weeklyDay: _weeklyDay,
            reminderEnabled: _reminderEnabled,
            reminderHour: _reminderHour,
            reminderMinute: _reminderMinute,
          ),
        );
      } else {
        // Keep the original store entry intact until the edit is submitted.
        final edited = Habit.fromJson(existing.toJson())
          ..name = name
          ..emoji = _emoji
          ..colorValue = _color
          ..frequency = _frequency
          ..weeklyDay = _weeklyDay
          ..reminderEnabled = _reminderEnabled
          ..reminderHour = _reminderHour
          ..reminderMinute = _reminderMinute;
        await HabitStore.instance.update(edited);
      }
      if (!mounted) return;
      unawaited(Haptics.medium());
      Navigator.pop(context);
      showSavedOnApp(
        message: existing == null ? 'Habit saved' : 'Changes saved',
      );
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        _notice('Could not save mission. Try again.');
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
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Row(
                children: [
                  SizedBox(
                    width: 40,
                    height: 40,
                    child: IconButton(
                      tooltip: appLabel(context, AppText.uiLabel7d9eb7acb13e),
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded, size: 22),
                      color: StitchTokens.onSurfaceVariant,
                      style: IconButton.styleFrom(
                        backgroundColor: StitchTokens.surfaceContainer,
                        shape: RoundedRectangleBorder(
                          borderRadius: StitchTokens.borderMd,
                        ),
                        padding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      widget.existing == null
                          ? 'Create a mission'
                          : 'Edit mission',
                      textAlign: TextAlign.center,
                      style: StitchTokens.headlineMd,
                    ),
                  ),
                  const SizedBox(width: 40),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        LocalizedText(AppText.uiMissionName, style: StitchTokens.labelLg),
                        const Spacer(),
                        Text(
                          '${_name.length} / 40',
                          style: StitchTokens.monoSm.copyWith(
                            color: StitchTokens.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    TextFormField(
                      initialValue: _name,
                      maxLength: 40,
                      maxLengthEnforcement: MaxLengthEnforcement.enforced,
                      onChanged: (value) => setState(() {
                        _name = value;
                        _nameError = null;
                      }),
                      style: StitchTokens.bodyMd,
                      decoration: InputDecoration(
                        hintText: appLabel(context, AppText.uiLabeled3198efc923),
                        errorText: _nameError,
                        counterText: '',
                        filled: true,
                        fillColor: StitchTokens.surfaceContainer,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: StitchTokens.borderLg,
                          borderSide: const BorderSide(
                            color: StitchTokens.outlineVariant,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        LocalizedText(AppText.uiChooseAnIcon, style: StitchTokens.titleMd),
                        const Spacer(),
                        Tooltip(
                          message: 'Paste a custom emoji',
                          child: InkWell(
                            onTap: _pasteEmoji,
                            borderRadius: StitchTokens.borderMd,
                            child: Container(
                              width: 36,
                              height: 36,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: StitchTokens.surfaceContainerHigh,
                                borderRadius: StitchTokens.borderMd,
                              ),
                              child: _icons.any((option) => option.$1 == _emoji)
                                  ? Icon(
                                      _selectedIcon,
                                      color: Color(_color),
                                      size: 22,
                                    )
                                  : Text(
                                      _emoji,
                                      style: const TextStyle(fontSize: 20),
                                    ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final width = (constraints.maxWidth - 5 * 8) / 6;
                        return Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final option in _icons)
                              Semantics(
                                button: true,
                                selected: _emoji == option.$1,
                                label: '${option.$2} icon',
                                child: InkWell(
                                  onTap: () {
                                    FocusManager.instance.primaryFocus
                                        ?.unfocus();
                                    unawaited(Haptics.tap());
                                    setState(() => _emoji = option.$1);
                                  },
                                  borderRadius: StitchTokens.borderMd,
                                  child: Container(
                                    width: width,
                                    height: 44,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: _emoji == option.$1
                                          ? StitchTokens.primaryContainer
                                          : StitchTokens.surfaceContainerLow,
                                      borderRadius: StitchTokens.borderMd,
                                    ),
                                    child: Icon(
                                      option.$3,
                                      size: 22,
                                      color: _emoji == option.$1
                                          ? StitchTokens.onPrimaryContainer
                                          : StitchTokens.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 20),
                    LocalizedText(AppText.uiFrequency, style: StitchTokens.titleMd),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        for (final option in const [
                          'Daily',
                          'Weekdays',
                          'Weekly',
                        ]) ...[
                          Expanded(
                            child: _choice(
                              option,
                              selected: _frequency == option,
                              onTap: () => setState(() => _frequency = option),
                            ),
                          ),
                          if (option != 'Weekly') const SizedBox(width: 8),
                        ],
                      ],
                    ),
                    if (_frequency == 'Weekly') ...[
                      const SizedBox(height: 12),
                      LocalizedText(AppText.uiWeeklyDay, style: StitchTokens.titleMd),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (var day = 1; day <= 7; day++)
                            _choice(
                              weekdayLabel(day),
                              selected: _weeklyDay == day,
                              onTap: () => setState(() => _weeklyDay = day),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 20),
                    LocalizedText(AppText.uiColor, style: StitchTokens.titleMd),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        for (final option in _colors) ...[
                          Semantics(
                            button: true,
                            selected: _color == option.$2,
                            label: option.$1,
                            child: InkWell(
                              onTap: () {
                                FocusManager.instance.primaryFocus?.unfocus();
                                unawaited(Haptics.tap());
                                setState(() => _color = option.$2);
                              },
                              borderRadius: BorderRadius.circular(18),
                              child: Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: Color(option.$2),
                                  shape: BoxShape.circle,
                                  border: _color == option.$2
                                      ? Border.all(
                                          color: StitchTokens.onSurface,
                                          width: 2,
                                        )
                                      : null,
                                ),
                              ),
                            ),
                          ),
                          if (option != _colors.last) const SizedBox(width: 12),
                        ],
                      ],
                    ),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: StitchTokens.cardDecoration(
                        color: StitchTokens.cardSurface,
                        borderRadius: StitchTokens.borderLg,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: StitchTokens.surfaceContainerHigh,
                              borderRadius: StitchTokens.borderMd,
                            ),
                            child: const Icon(
                              Icons.notifications_active_rounded,
                              color: StitchTokens.success,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                LocalizedText(AppText.uiDailyReminder,
                                  style: StitchTokens.titleMd,
                                ),
                                InkWell(
                                  onTap: _pickReminderTime,
                                  child: Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      _time,
                                      style: StitchTokens.monoSm.copyWith(
                                        color: StitchTokens.secondary,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: _reminderEnabled,
                            activeTrackColor: StitchTokens.primaryContainer,
                            onChanged: (value) {
                              FocusManager.instance.primaryFocus?.unfocus();
                              unawaited(Haptics.tap());
                              setState(() => _reminderEnabled = value);
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: SizedBox(
                width: double.infinity,
                height: 44,
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: StitchTokens.primaryContainer,
                    foregroundColor: StitchTokens.onPrimaryContainer,
                    shape: const StadiumBorder(),
                    textStyle: StitchTokens.labelLg,
                  ),
                  child: Text(
                    widget.existing == null ? 'Create mission' : 'Save changes',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _choice(
    String label, {
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: selected
          ? StitchTokens.primaryContainer
          : StitchTokens.surfaceContainerLow,
      borderRadius: BorderRadius.circular(StitchTokens.radiusFull),
      child: InkWell(
        onTap: () {
          FocusManager.instance.primaryFocus?.unfocus();
          unawaited(Haptics.tap());
          onTap();
        },
        borderRadius: BorderRadius.circular(StitchTokens.radiusFull),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: StitchTokens.labelLg.copyWith(
              color: selected
                  ? StitchTokens.onPrimaryContainer
                  : StitchTokens.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}
