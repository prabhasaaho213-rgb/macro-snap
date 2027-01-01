# First-tab performance checks

The shell prepares Habits, Health and Scan incrementally after interaction
settles. It never prepares Admin, opens the camera or requests health permissions
as part of warmup. Cold tabs skip the slide on their initial build. Visited tabs
retain their state. Native work on visible Scan and Health tabs waits for the
transition to settle and is cancelled when the user leaves early.

## Automated checks

Run `flutter test test/tab_warmup_test.dart test/tab_activation_test.dart test/tab_page_reveal_test.dart test/main_shell_swipe_test.dart`.
These tests check incremental preparation, hidden-tab side effects, rapid
switching and retained state. They do not measure device frame times.

## Device verification

1. Run `flutter run --profile -d <device-id>` on an Android phone.
2. In Flutter DevTools Performance, record the first Home → Scan → Habits →
   Health switches immediately after launch, then repeat them after idle
   preparation. Test both free and Pro accounts and camera permissions.
3. Repeat with a long meal/habit history, during scrolling, and after resuming
   from the background. Check UI and raster frame times separately. The frame
   budget is about 16.7 ms at 60 Hz and 8.3 ms at 120 Hz.
4. Compare missed frames and p95/p99 frame times with the previous release.
   Check memory after all tabs have been visited. Investigate native camera
   work with Android system tracing if the Flutter timeline does not explain
   a stall.
5. Repeat after changes to screen initialization, navigation or platform
   plugins. Record the device, refresh rate, build and traces with the result.
