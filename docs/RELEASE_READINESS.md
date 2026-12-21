# Release readiness review

## Play and Razorpay

The Play AAB uses Play Billing and hides external checkout and GitHub update links.
The separately signed GitHub APK is built with
`--dart-define=MACROSNAP_GITHUB_DIRECT_BILLING=true` and can show Razorpay when
the backend enables it. Back up and sync first when switching channels. Different
signing certificates can require uninstalling the previous app.

Before a public Play release, create and activate the monthly and yearly
subscriptions and their base plans, configure Android Publisher access and
authenticated Pub/Sub push, and send a Play test notification. Run
`node tools/check_play_setup.js` in the backend with its production credentials
provided securely. A 401 from an unauthenticated request confirms only that the
notification endpoint rejects that request. It does not verify delivery.

Test purchase, pending, renewal, cancellation, refund, expiry, restore, account
switching and account deletion with license testers. Check Razorpay checkout and
webhook delivery with an appropriate test transaction, and confirm live KYC,
international recurring eligibility and fees in the Razorpay account.
Keep Email/Password enabled for legacy recovery accounts.

## Data Safety review worksheet

Review this code-based inventory against the shipped SDK versions, production
configuration and actual data handling before submitting Play's declaration.
The Play Console declaration and legal review require the publisher's approval.

| Data | Why it may be collected or shared |
| --- | --- |
| Email, account ID, display name | Authentication, account sync and optional leaderboard |
| Meal logs, nutrition targets, weight, height, habits and water | Account sync, personalized nutrition and progress |
| Steps and active calories | Optional Health Connect access and activity display; daily step totals can sync |
| Meal photos | Sent to the backend and Gemini for analysis; eligible users can opt into cloud photo backup |
| Subscription and purchase identifiers, status | Verify access and manage subscriptions through the applicable billing provider |
| Crash and technical diagnostics | Crashlytics in release builds |
| Invite events, leaderboard display name and area | Optional community features; leaderboard details are visible to users in the same area |

Confirm whether each category is optional, the purposes, encryption in transit,
deletion behavior, service-provider processing and any SDK collection in the
actual build. Check the public policy at the listing URL and monitor the privacy
contact. Obtain legal review for GDPR and CCPA obligations.

The Play declaration has a saved draft and its privacy-policy URL points to the
updated public policy. The form reviewed most recently selected phone number,
installed apps, in-app messages and purchase information. Razorpay documents
UPI app detection for its Android SDK. Verify per-type purposes, required
versus optional collection and sharing against all distributed versions and
the SDK disclosures before submitting changes. The current app source has no
phone-number sign-in or calendar permission.

## 1.5.81 verification

The setup save now also handles preferences initialization errors through the
normal retry path. A regression test simulates that failure. Local verification
covered Flutter analysis and tests, backend lint and tests, and both Firestore
rules suites. Real-device offline setup remains to be checked.

The pinned backend includes `websocket-driver` 0.8.3 to address the reported
transitive advisories. The production-only npm audit still reports moderate
advisories in upstream dependencies. Review those with upstream upgrades and
retest before changing major Firebase Admin versions.

## Verification notes, 2026-12-22

- Play Console reports production 1.5.62. The current source and its merged
  release manifest contain no calendar or contacts permission. The 1.5.62
  source tag also has no calendar permission or phone-auth flow. Older test
  tracks and SDK behavior still need review before final certification.
- A Data Safety draft was saved removing calendar events, contacts, email
  messages, SMS/MMS, web browsing history and other financial info. Phone
  collection was changed to optional and its analytics, developer-communication
  and personalization purposes were removed. The draft has not been submitted.
  Razorpay can collect contact and payment information at checkout, so phone
  number was retained. Confirm SDK-specific handling, installed-app collection,
  sharing and all older distributed tracks before submitting.
- The merged release manifest includes READ_BASIC_PHONE_STATE from Razorpay and
  legacy external-storage permissions from CameraX. Permission names alone do
  not establish which data is collected. Firebase Crashlytics and installations
  collect diagnostic and installation identifiers. Review the SDK disclosures:
  https://firebase.google.com/docs/android/play-data-disclosure and
  https://razorpay.com/privacy-policy/.
- Offline setup was tested with a deliberately stalled cloud fetch in a Flutter
  widget test. Device airplane-mode testing remains unverified without a device.
  Preference initialization and legacy cleanup have bounded waits.
- Production Play Console showed no subscriptions. The local Play checker
  could not obtain credentials. Pub/Sub configuration and environment variable
  names alone do not prove delivery. A real Play test notification and purchase
  tests remain necessary. The matching backend commit
  `4345e606eb6bd64565559ca3d159a0b224cd4397` was deployed to Vercel
  production and its health endpoint reported Firestore available.
- No `gemini_usage` events were returned in the available 50-minute production
  log window. Use Google billing data and longer-term aggregate telemetry to
  measure real cost; the example below remains an estimate.

## Language and food evaluation

Review all seven locales with native speakers and test Arabic RTL, large text,
and navigation on Android. Translate listing text and capture localized
screenshots using non-personal test accounts.

The food accuracy evaluation needs a licensed, consented, labeled photo set.
Follow `backend/tools/FOOD_EVALUATION.md` in the combined source archive. Record
the model, cuisine, reference calories, failures and error metrics. Obtain a
budget before running the paid API evaluation.

## Gemini cost estimate

The source defaults to `gemini-3.5-flash-lite`; production can override it with
`GEMINI_MODEL`. Google lists standard paid input at $0.30 and output at $2.50
per million tokens, including thinking tokens, as checked on 2026-12-20.
Verify the actual model and current rates at
https://ai.google.dev/gemini-api/docs/pricing#gemini-3.5-flash-lite.

Example only, using 2,000 input and 600 output tokens per scan, costs $0.0021
per scan. At 10 scans daily for 30 days that is $0.63 per user, or $630 for
1,000 users at the maximum. Actual usage, retries, chat and diet generation
change the total. This is not a measured production cost.

Set `GEMINI_INPUT_USD_PER_MILLION` and `GEMINI_OUTPUT_USD_PER_MILLION` to the
verified model's rates in the backend. The `gemini_usage` log event includes
token counts and a cost estimate when rates are configured. Review aggregate
usage and project quotas before setting a production budget.
