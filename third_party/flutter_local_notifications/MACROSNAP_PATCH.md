# MacroSnap Android scheduling patch

Based on flutter_local_notifications 18.0.1 (license included). The Android
`zonedSchedule` entry point preserves a supplied future first occurrence when
it is later than the next matching time. The plugin's normal rescheduling code
handles subsequent weekly occurrences. This lets a completed habit skip today
without exhausting its reminders after seven days.

Recheck this behavior when upgrading the upstream plugin. Android device
verification is needed for notification delivery, reboot, and timezone changes.
