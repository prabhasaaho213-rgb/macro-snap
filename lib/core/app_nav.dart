import 'package:flutter/material.dart';

/// Global navigator key attached to the app so notification taps and other
/// non-widget code can navigate when no BuildContext is available.
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

/// Global messenger key, so non-widget code can tell the user that something
/// went wrong on the screen they are looking at. Used by the uncaught-error
/// handler in `main.dart`: a release build swallows async errors to stay
/// alive, which used to leave the app visibly running with a broken feature
/// and nothing said about it.
final GlobalKey<ScaffoldMessengerState> appMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

/// Shared index of the active tab in [MainShell]:
/// 0 = Home, 1 = Scan, 2 = Habits, 3 = Health, 4 = Admin (when authorized).
/// Bottom navigation and gesture handlers update this; [MainShell] reads it
/// in initState and listens for changes.
final ValueNotifier<int> shellTabIndex = ValueNotifier<int>(0);

/// A notification destination waiting for the authenticated shell to become
/// available. Notification taps can start the app from a terminated state,
/// while Firebase restore and the sign-in gate are still running; keeping the
/// request here prevents navigation from being silently dropped.
enum AppNotificationDestination { home, habits, subscription, admin }

final ValueNotifier<AppNotificationDestination?>
pendingNotificationDestination = ValueNotifier<AppNotificationDestination?>(
  null,
);

void requestNotificationNavigation(AppNotificationDestination destination) {
  pendingNotificationDestination.value = destination;
}

void clearNotificationNavigation(AppNotificationDestination destination) {
  if (pendingNotificationDestination.value == destination) {
    pendingNotificationDestination.value = null;
  }
}

/// True while the Scan tab is the one on screen in [MainShell].
///
/// [ScanScreen] watches this to pause the camera preview when the tab is
/// hidden and resume it on return. Pausing is near-instant; the alternative
/// (letting the tab be destroyed and re-creating the [CameraController] on
/// every visit) showed a second or two of black while the camera re-opened.
final ValueNotifier<bool> scanTabVisible = ValueNotifier<bool>(false);

/// True while the Health tab is the one on screen in [MainShell].
///
/// The dashboard polls Health Connect every few seconds while it is visible;
/// without this signal it would keep polling from a hidden tab and drain the
/// battery for a screen nobody is looking at.
final ValueNotifier<bool> healthTabVisible = ValueNotifier<bool>(false);

/// Switches the app shell to the given tab [index].
///
/// The shell is the app's `home` route for authenticated users, so just
/// updating the shared index is enough — [MainShell] picks it up via its
/// initState read and the change listener. We deliberately never push a
/// shell over the login/onboarding gate here, so an unauthenticated tap
/// simply lands the user on the normal login flow instead of bypassing it.
void openShellTab(int index) {
  shellTabIndex.value = index;
}
