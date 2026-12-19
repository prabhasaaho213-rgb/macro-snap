# MacroSnap — project handoff

The current version and build number are in [pubspec.yaml](pubspec.yaml).

## Stack

- Flutter (Dart 3). Android is the supported release platform.
- Firebase Auth supports Google and verified email/password sign-in. Cloud Firestore stores synced data. New purchases use Razorpay only in the separately distributed GitHub APK. The Play Store build offers no new purchases until an eligible billing programme is configured; existing Play subscriptions can still be restored.
- The Node backend owns payments, Pro entitlements and the authoritative scan
  allowance. It is a separate deployable service; its source is also included
  in this workspace archive under `../backend/`.

## Layout

```
lib/
  core/        theme, navigation, haptics, shared limits
  models/      MealRecord, Habit, DietProfile, BMI
  screens/     Home, Scan, Result, Habits, BMI, Profile, Settings, Subscription…
  services/    stores (meal/habit/weight/recent), Gemini, Razorpay,
               SubscriptionService, ScanGate, BadgeService, ShareService,
               notification + reminder registry
  widgets/     animation primitives, cards, gauge, charts, splash, badge board
test/          widget + unit tests (run all of them before a release)
android/       Gradle config and manifest; signing credentials are supplied locally
firestore.rules  data-access rules; deploy with `firebase deploy --only firestore:rules`
```

### The three big screens are split by feature

`home_screen.dart`, `result_screen.dart` and `habits_tab.dart` used to be
1,600–2,000-line files. Each is now a thin screen plus `part` files, grouped by
what the widgets are for:

```
home_screen.dart (360)   + home_screen_header / _calories / _week / _meals
result_screen.dart (381) + result_screen_states / _results / _dish / _dialogs
habits_tab.dart (451)    + habits_tab_cards / _mission / _sheets
```

The parts stay in the same library (they are `part of` the screen), so the
builders keep access to the screen's private state without threading a dozen
parameters through. `_rebuild()` exists only because `setState` is `@protected`
and an extension is not a `State` subclass — it is not a second state machine.

Truly self-contained pieces were lifted out as real widgets in `lib/widgets/`:
`MacroBar`, `NutrientRow`, `SwipeActionBackground`. They rebuild independently
of the screen, and `SwipeActionBackground` has its own shape test.

When adding UI to one of these screens, put it in the part file that matches its
feature; a new 400-line screen method is how these files got to 2,000 lines.

The leaderboard is split into its screen and controller, rankings, score
summary, and location picker. The health dashboard, onboarding, and diet
plan are the next candidates for the same refactor.

## Build and release

```bash
flutter pub get
flutter analyze          # must be clean
flutter test             # must be green
flutter build appbundle --release
flutter build apk --release
```

Release uploads use `android/key.properties` + `android/upload-keystore.jks`.
Both are deliberately kept out of source archives and out of git. The upload
certificate is registered in Play Console to accept uploads. Google Play then
re-signs delivered builds with the Play App Signing certificate, so Google
Sign-In for Play installs requires that Play App Signing SHA-1 and SHA-256 be
registered on the Firebase Android app. Debug builds need their debug
certificate registered separately. Do not assume the upload certificate is
the Play Sign-In certificate.

Release checklist: analyze, tests, `aapt dump badging` for versionCode/name,
`apksigner verify --print-certs` to confirm the upload certificate matches the
previous release, install from a Play internal track to verify Google Sign-In
with the Play App Signing certificate, and verify that new purchases are absent
while existing Play subscriptions still restore. Test Razorpay checkout and
webhook activation with the separately distributed GitHub APK before rollout.

## Privacy Policy hosting

GitHub Pages publishes the policy and account-deletion pages from the docs
directory. The legacy Privacy Policy address redirects to the current site
for users on older builds. Keep the redirect available while those builds
are in use.

## Environment / credentials

- `android/app/google-services.json` — Firebase project config; required.
- Keystore + `key.properties` — machine-only, never committed.
- No API keys live in the app: scans and payments go through the backend, and
  the client authenticates with a Firebase ID token.
- CI (`.github/workflows`, `codemagic.yaml`) expects the signing material as
  secrets, not files in the repo.

## Crash reporting

Release builds report to **Firebase Crashlytics** (`lib/services/crash_reporting.dart`).
Collection starts after `Firebase.initializeApp()` and is release-only: debug
and profile builds stay local so the dashboard is not polluted. Uncaught
framework/platform/zone errors are recorded as fatal; caught errors go through
`logError('<Class.method>', e, st)` as non-fatal. Every `catch` that can hide
a real failure — meal sync writes/deletes, habit sync, payment verification,
the delete-account server call, notification action handling — reports that
way. What `debugPrint` still covers is intentionally local-only chatter: the
CrashReporting sink's own fallback line, notification logging that runs in a
background isolate where Crashlytics may not be initialised, and startup
trace lines. Reporting is best-effort and never throws — a failure to report
can never break startup.

## Owner / admin access

The owner's free Pro and the admin exemptions are a Firebase **custom claim**
(`admin: true`), never an email address. The app reads the claim from its ID
token (`SubscriptionService.isAdmin`), `firestore.rules` checks
`request.auth.token.admin == true`, and the backend does the same in
`isAdminUser()`.

The claim is minted by the backend at boot from `ADMIN_EMAIL` (comma-separated
if more than one) using the Admin SDK — that env var is the only place the
address lives. Until the claim has been set once, the owner has no admin
privileges: run the backend with `ADMIN_EMAIL` set, or set the claim manually.
The client refreshes its ID token on sign-in, so a newly granted claim takes
effect at the next sign-in/restart.

## Release build gotcha

`android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java` is
repo-ignored and regenerated by the tool. A stale copy left by `flutter test`
registers the dev-only `integration_test` plugin, and the next
`flutter build apk --release` then dies in `compileReleaseJavaWithJavac` with
`package dev.flutter.plugins.integration_test does not exist`. Delete the file
and rebuild; the build writes a release-clean one (no dev-only plugins).

## Sign-in is required

There is no guest / anonymous entry point: the login screen offers Google
sign-in only, and the app's data is always attached to an account. Do not add
`signInAnonymously` or a "continue without an account" button — the product
decision is that using MacroSnap requires an account.

Note the misleading filename: `lib/screens/phone_login_screen.dart` is the
Google sign-in screen (`PhoneLoginScreen`, `_signInWithGoogle`). No phone/SMS
authentication exists anywhere in the app — no `signInWithPhoneNumber`, no
`verifyPhoneNumber`, no OTP UI. The name is a leftover from an abandoned plan;
rename it only together with its four call sites (`app.dart`,
`settings_screen.dart` ×2, `subscription_screen.dart`, and
`test/large_text_regression_test.dart`).

The `guest_*` / empty-account handling that remains throughout `lib/services`
is NOT a guest mode; it is how the app represents "no account is currently
active" (a signed-out device, or the moment before auth state restores). Older
releases stored the account identifier (normally the Google email) under the
`phone` preference. Startup migrates it to `account_identifier` and retains the
legacy value if the new preference cannot be saved. These paths keep the
unprefixed legacy partition and skip cloud calls silently.

## Local partition suffixes

Every per-account store is keyed `<base>_<suffix>`, where the suffix is
`<sanitised id>_<6-char FNV hash>` (`AccountPartition.suffix`). The hash was
added because sanitising alone collided: `a.b@x.com` and `a_b@x.com` both became
`a_b_x_com` and shared one partition. The pre-hash suffix is still available as
`legacySuffix` and is used only by `AccountPartition.ensureCurrent`, which runs
at bootstrap and after sign-in to move an existing install's data forward
(prefs keys, and `meals.json` / `meals_<old suffix>.json` via MealStore's
migration chain). It only ever copies when the destination is missing, and it
cannot migrate other accounts — it has no way to reverse a sanitised suffix
back into an email, and must not guess.

## Cloud retry queue

`pending_sync_queue.dart` records meal ids whose Firestore write failed and
replays them at launch and on every resume, so a meal logged offline is not
silently phone-only. It also records which ids were confirmed in the cloud
(`synced_meal_ids`), which is what lets `MealStore` apply a deletion made on
another device without ever pruning history it has not confirmed. Both key sets
are per account and are on the account-deletion wipe list.

## Known gaps

- Existing Play subscriptions still need restore, renewal, cancellation and
  refund verification on an internal track with license testers. The Play build
  currently has no new purchase entry point. Razorpay checkout, webhook
  delivery and Pro activation need an end-to-end test in the GitHub APK.
- Cloud data reconciles on launch and app resume. Meals and habits merge by
  record id: the latest `updatedAt` wins for edits to the same record, while
  independent records are retained. Water entries merge by calendar day;
  legacy entries without timestamps keep the higher count until a new edit
  supplies a version. Deletes use tombstones so an older offline device cannot
  recreate a removed meal or habit. This is periodic two-way sync, not an
  always-on real-time listener; a change on another device appears on the next
  launch or resume. Keep the Firestore rules and account-deletion backend in
  step with `firestore.rules` and the meal tombstone collection. Before release,
  publish the matching backend commit and update the source-zip backend pin;
  deploy the matching Firestore rules. Older app builds that lack versioned
  merge metadata will be denied writes rather than silently overwriting newer
  multi-device data.
- Pro state has four inputs: `users/{uid}` in Firestore, `/subscription/status`,
  `/me/entitlements` and `/me/payment/status`, cached in prefs by
  `SubscriptionService`. They agree today because the server writes all of them
  from the same webhook, but nothing enforces that. Anything that costs money
  must still be gated server-side (scans and photo upload already are).
- Leaderboard points are recomputed by the backend from the account's meal,
  habit, water, weigh-in, and step records. The client reports profile and area
  data; it does not write score values. Keep this server-side scoring path when
  adding rewards or moderation features.
- Play Console install totals come from Google's aggregate Statistics reports
  and may lag behind the Play Store's public download milestone. Active/free/
  Pro Play counts require a signed-in account that has opened a Play-installed
  app. The install alert fires at the app's first launch, not at download time.
- Leaderboard entries expose the chosen display name and the state/district to
  every signed-in user in that area. The privacy policy says so — keep it in
  step if the exposed fields change.
- Reminders are scheduled INEXACTLY (`AndroidScheduleMode.inexactAllowWhileIdle`).
  `SCHEDULE_EXACT_ALARM` was removed deliberately: Google Play restricts exact
  alarms to alarm-clock/calendar apps, and shipping it on a nutrition app risks
  a rejected update. Reminders can therefore arrive a few minutes late (more in
  deep battery savers). Do not re-add the permission without deciding to accept
  that review risk.
- `firestore.rules` must be deployed; editing the file alone changes nothing.
  The `analytics/{uid}` rule now also bounds the nested `navAb` map.
- The privacy policy (`PRIVACY_POLICY.md` and `docs/index.html`) discloses
  local photo retention and cloud photo backup, which is enabled by default for
  signed-in free and Pro accounts. If either feature changes, update both
  policy copies and the Play Data Safety form.
