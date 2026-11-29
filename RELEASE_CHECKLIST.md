# Release checklist

Run this on a real phone, with the release build (not a debug build), before
every release. Automated gates (`flutter analyze`, `flutter test`, the Firestore
rules emulator suite) run in CI and are not repeated here — these are the checks
that need hardware, a real account and real network conditions.

Record the result of each item in the release notes. A failed item is a release
blocker, not a known issue.

## Account switch

1. Sign in as account A. Log a meal, walk steps, open Rank and Health.
2. Sign out, sign in as account B (a different account).
3. Check that B sees **none** of A's meals, weight history, recent foods,
   habits, badges, Pro state, leaderboard row or step total.
4. Sign back in as A and confirm all of A's data is still there.

## Steps across a reboot

1. Walk at least 1,000 steps with the app in the foreground.
2. Reboot the phone without opening the app.
3. Walk another 1,000 steps.
4. Open the app: today's total must include the steps from **before** the
   reboot. Steps must never go backwards.

## Offline meal logging

1. Turn on airplane mode.
2. Scan (camera path may fail — use manual entry) and log a meal.
3. Confirm the meal appears immediately and is marked as pending sync.
4. Turn airplane mode off, reopen the app and confirm the meal reaches the
   account (sign in on another device, or reinstall and restore).

## Health Connect denied

1. Fresh install; when Health Connect asks for permission, deny it.
2. The app must open, count steps from its own sensor, and show a clear,
   non-blocking reason that Health Connect data is unavailable.
3. Granting the permission later must start pulling data without a reinstall.

## Notifications after a reboot

1. Enable habit reminders and the daily reminder.
2. Reboot the phone. Do **not** open the app.
3. Wait for the next scheduled reminder. It must arrive, with the MacroSnap
   icon (not the generic Android icon).
4. Tap it: the app opens on the right screen.

## Payment cancel and retry

1. Start the Pro subscription and cancel out of the Razorpay sheet.
2. The app must stay on the free plan: no Pro features, no "subscribed" state,
   and no repeated charge prompt.
3. Start again and complete the payment. Pro must unlock immediately and
   survive a reboot.
4. Cancel the subscription from the Razorpay/Play surface and confirm the app
   returns to free at the end of the paid period.

## Staged rollout

1. Publish to the Play Console at **10%**, watch the crash rate for 24 hours
   (target: at least 99.5% crash-free users).
2. Raise to **50%** if the crash rate holds, then **100%**.
3. Halt the rollout and ship a fix if the crash rate drops below the target.
