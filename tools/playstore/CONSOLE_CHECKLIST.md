# Release and Play Console checklist

This replaces the old 1.5.17 checklist. Do not follow its references to ₹1/₹49
pricing, free scans, referral rewards, or old release files.

## Product behavior in this source

- Pro is ₹99/month or ₹999/year through Razorpay. There is no free trial or
  introductory ₹1 month.
- Free accounts have no AI photo or barcode scans. Pro accounts have up to 10
  combined photo and barcode scans per IST day; the server enforces the limit.
- AI diet plans and Guru are Pro-gated. Manual meal logging and ordinary habit
  tracking remain available without Pro.
- The Settings “Invite friends” action shares the public Play Store link. It
  does not award free Pro. Private Friends League invite codes are separate.
- Meal-photo cloud backup is enabled by default for signed-in accounts and is
  available to free and Pro accounts. Users can turn it off in Settings.

## Verify before publishing a release

These items require access to the live consoles or a release-signed build; the
source tree alone cannot prove that the production settings match.

1. **Version and artifacts.** Confirm `app/pubspec.yaml`, the version check in
   CI, and the release tag agree. Upload the AAB built from that exact commit.
2. **Backend deployment.** Confirm the production deployment is on the intended
   source commit and its health endpoint responds. Check deployment logs for
   missing required environment configuration; never copy secret values into
   this file or the repository.
3. **Firestore rules.** Compare the published rules with `app/firestore.rules`.
   Verify cross-account reads and writes are denied, and that the account's
   own meal, habit, and profile data still syncs.
4. **Razorpay plans and notifications.** In Razorpay, verify the recurring
   monthly and yearly prices are ₹99 and ₹999. Use test mode to exercise a new
   subscription, renewal, cancellation, and webhook retry. Confirm the admin
   notification and revenue dashboard update from a verified webhook.
5. **Play listing and privacy links.** Review the live listing against
   `tools/playstore/listing.md`; make sure it does not promise free scans,
   unlimited scans, or referral Pro. Open the privacy and account-deletion
   links from a private browser window.
6. **Android sign-in configuration.** Verify the API key is restricted to
   `com.macrosnap.macro_snap` and includes both the upload-certificate and Play
   App Signing SHA-1 fingerprints. Test Google sign-in from a Play-installed
   internal-test build.
7. **App Check.** Review App Check metrics before enabling enforcement. Confirm
   real Play-installed builds are attested before changing enforcement.
8. **Device smoke checks.** On an installed build, check account restore after
   reinstall, steps while offline and with Health Connect disconnected, Pro
   scan quota/reset, meal-photo backup and opt-out, invite-link sharing, profile
   navigation, and account deletion using a disposable account.

Do not run a historical tombstone migration or change production keys unless a
specific deployment requires it and the owner has verified the current database
state. The legacy deletion-fingerprint code is retained for old records; it is
not part of current checkout eligibility.
