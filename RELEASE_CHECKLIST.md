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

## Account deletion

1. On account A, join the leaderboard, join a friends league and log a weigh-in,
   meals and steps.
2. Delete the account from Settings. It must report success, not "partly
   deleted".
3. From account B (or a second phone), open the public board: A's row must be
   gone from the India, state and district boards, and from the league.
4. Delete and reinstall, then sign in with A's identifier: it must create a
   fresh account with no meals, weight, steps or board row. A's old data must
   never come back.

## Leaderboard join, move and leave

1. Join from a fresh install: the row appears on all three boards and survives
   a reinstall (sign in again and the board still shows you).
2. Change district: the row must leave the old district board and appear on the
   new one — never on both.
3. Change district four times in one week: the fourth move is refused and the
   row stays on the third area.
4. Leave: the row disappears from every board and a reinstall still says you
   left (it must not ask you to join again).

## Friends-league invite on a fresh install

1. From account A, create a league and share the invite link.
2. Open that link on a phone where MacroSnap was just installed (never opened):
   it must land on the invite screen with the league named, and joining must
   put the account on the league board.
3. Open the same link signed out, and again signed in as the league owner: both
   must explain what the link is instead of failing silently or opening an
   empty browser page.

## App-link verification

1. With the release build installed, run
   `adb shell pm get-app-links <applicationId>`: the state must be `verified`
   for the domain the invite links use, and the site must serve
   `/.well-known/assetlinks.json` over HTTPS with the release signing
   certificate's SHA-256.
2. Tap a link from a message app (not the browser) and confirm it opens
   MacroSnap rather than a chooser or a web page.

## Play pre-launch report

1. Upload the release AAB to a new internal-testing track and open the
   pre-launch report.
2. Read the **crashes**, **ANRs**, **accessibility** and **security** sections:
   no new crash cluster, no ANR, and no unresolved "cleartext traffic" or
   exported-component warning.
3. Install the device-lab build and repeat the account-switch and offline-meal
   checks above on at least one low-end device from the report.

## Staged rollout

1. Publish to the Play Console at **10%**, watch the crash rate for 24 hours
   (target: at least 99.5% crash-free users).
2. Raise to **50%** if the crash rate holds, then **100%**.
3. Halt the rollout and ship a fix if the crash rate drops below the target.

## Firebase production settings

- In Google Cloud Credentials, match the Android client key to the Firebase
  config for the app. Check its allowed APIs against Firebase's requirements.
  The public Android key must never allow the Gemini Developer API.
- If you apply an Android application restriction, allow the shipping package
  and Play App Signing SHA-1. Include the direct APK's signing SHA-1 if you
  distribute it separately. Test Google Sign-In and Firestore on a Play build
  and a direct APK with the proposed restrictions before rolling them out.
- Confirm the Android Play Integrity registration and review App Check
  metrics before enabling enforcement on Firestore. Check Authentication
  separately if the project uses Identity Platform. Test both distribution
  channels before enforcing any service.
- The Flutter app initializes App Check, and the backend verifies attestation
  on the pre-sign-in Play install report. Firebase service enforcement and
  Cloud key restrictions are managed in their consoles.
