# Release setup and verification

## Google Play subscriptions

The current Play Store build disables new purchases and retains restore for
existing Play subscribers. The setup below is for any future decision to
re-enable Play Billing. Direct Razorpay checkout is available only in the
separately distributed GitHub APK.

1. In Play Console, create and activate the subscription products `macrosnap_pro_monthly` and `macrosnap_pro_yearly` with their respective auto-renewing base plans. Set prices and availability for each supported region before re-enabling Play purchases.
2. Enable the Google Play Developer API in the Cloud project. Grant the backend service account access to the MacroSnap app in Play Console, including the permission to view financial data and orders. Configure `FIREBASE_SERVICE_ACCOUNT_JSON` securely on the backend or use Application Default Credentials with the appropriate Play permissions. Set `PLAY_PACKAGE_NAME`, `PLAY_MONTHLY_PRODUCT_ID` and `PLAY_YEARLY_PRODUCT_ID` if the defaults differ.
3. Configure a Cloud Pub/Sub topic and authenticated push subscription to `/payment/google-play/notifications`. Give the Play notification service account publisher access to the topic. Set `PLAY_PUSH_AUDIENCE` to the exact push audience and `PLAY_PUSH_SERVICE_ACCOUNT` to the push identity email. Enable real-time developer notifications in Play Console and send a test message.
   From the backend directory, run `node tools/check_play_setup.js` with authorized Google credentials. This checks products and push configuration. Confirm notification delivery separately in the backend logs.
4. Enable Email/Password in Firebase Authentication. Test Google sign-in, email verification, password reset, and linking email sign-in to an existing Google account. Separate accounts are not automatically merged.
5. Deploy the backend and matching Firestore rules before distributing an app that re-enables Play purchases. Use an internal testing track and license testers to test purchase, pending, renewal, cancellation, expiry, restore, refund and account switching. Existing Razorpay entitlements remain supported.
6. Play alternative billing is subject to program eligibility and reporting requirements. The app does not offer a new Razorpay checkout for Play users.

Official guidance: https://developer.android.com/google/play/billing/getting-ready and https://developer.android.com/google/play/billing/backend

## Privacy and Play listing

- Review `PRIVACY_POLICY.md` against actual production data flows and publish the updated policy at the listing URL.
- Review the Play Console Data Safety form against the shipped build, backend and SDKs. Check health and fitness data (including Health Connect and phone steps), meal photos, food and nutrition entries, profile and account identifiers, purchase history, app interactions and crash diagnostics. Review collection, sharing, purpose, encryption, deletion and retention for each applicable type. Check speech-service processing and whether any SDKs collect additional data. Do not submit this checklist without verifying actual production behavior.
- The privacy choices screen and first AI use offer an optional Gemini processing choice. Users can withdraw it in Settings. Review GDPR legal bases, consent and withdrawal, data subject request handling, retention and processors with qualified counsel. For applicable CCPA requests, assess sale/sharing and opt-out obligations for the actual business practices. The in-app contact and export are available; the export covers locally available records.
- Localized listing drafts are in `docs/play-listing/`. Review and enter them under the corresponding Play Console languages. Translate screenshots separately and remove personal information.
- See https://support.google.com/googleplay/android-developer/answer/10787469 for the current Data Safety guidance.

## Food and language checks

- Set the server-only `USDA_FDC_API_KEY` for the USDA branded-food fallback. Submitted products enter a private pending-review collection and are not automatically published.
- Run `flutter gen-l10n`, `flutter analyze`, `flutter test`, and backend `npm run lint` and `npm test`. Check Arabic RTL, large text and all critical flows on devices. Static screen labels use ARB resources. Review machine-assisted translations with native speakers and check remaining dynamic copy.
- For a labeled photo benchmark see `backend/tools/FOOD_EVALUATION.md`. No accuracy figures have been measured without an authorized dataset.

## Privacy request operations

The in-app Privacy requests page opens an editable email to macrosnap7@gmail.com. It is available from sign-in and Settings. A draft is not a submitted request. Monitor that mailbox and confirm the address is controlled by the operator before release. Provide an alternative contact channel if email is unavailable.

Record the receipt date and request type, assess applicable rights and deadlines, and respond through a secure channel. Verify identity for access, correction, portability and deletion as appropriate. Do not require account creation or identity verification for a sale/sharing opt-out. Determine which systems and processors are affected, apply the request, and document completion. Review actual data flows, vendor contracts, retention, and any applicable sale/sharing or sensitive-data obligations with qualified counsel. These manual steps require an operating process outside the app.

Account deletion stops linked Play renewals before deleting the stored purchase-token index. A failed Play cancellation blocks deletion and asks the user to check Play subscriptions and retry. The current paid period may remain active. Test this flow with license testers and verify cancellations in Play Console before release.

Leaderboard city data is adapted from GeoNames cities15000 and admin1CodesASCII under CC BY 4.0. See tools/generate_leaderboard_cities.py and https://www.geonames.org/export/.
