# Authentication and payments

Google sign-in is the normal entry point. Existing password-only accounts can
recover with their verified email and password, then link the matching Google
account without changing their Firebase UID. Password reset is available in
the recovery dialog. Keep Email/Password enabled in Firebase Auth while these
accounts exist. Unverified password sessions cannot access account data.

## Distribution

The Play AAB uses Google Play Billing with monthly and yearly prices returned
by Play. The separately distributed GitHub APK does not offer new purchases.
Build the latter with
`--dart-define=MACROSNAP_GITHUB_DIRECT_BILLING=true`. Do not add external
checkout links to the Play build. Alternative billing in Play requires
applicable program enrollment and implementation of its requirements.

## Google Play setup

1. In Play Console create and activate `macrosnap_pro_monthly` and
   `macrosnap_pro_yearly` with auto-renewing P1M and P1Y base plans, prices,
   and eligible regions. Test through an internal track with license testers.
2. Enable the Android Publisher API and grant the backend service account
   access to this app and the required subscription/order permissions.
3. Set the backend's `PLAY_PACKAGE_NAME`, product IDs, and securely configured
   Firebase service-account credentials. Configure authenticated Pub/Sub push
   to `/payment/google-play/notifications`; set the exact audience URL and
   push service account email in `PLAY_PUSH_AUDIENCE` and
   `PLAY_PUSH_SERVICE_ACCOUNT`.
4. Deploy the backend and Firestore rules first. Run
   `node tools/check_play_setup.js` in the backend with credentials supplied
   securely. Send a Play test notification and confirm the backend receives it.
5. Test purchase, pending, renewals, cancellation, expiry, restore, refunds,
   account switching and deletion with license testers. Existing purchases
   tied to the same obfuscated account ID can be restored. Older records with
   no verifiable token require support reconciliation in Play Console before
   switching payment providers. Do not cancel or refund users automatically.

The backend verifies purchases with Android Publisher, checks account ownership,
and processes authenticated renewal notifications. Account deletion stops
known Play renewals before removing the token index. If cancellation cannot be
confirmed, deletion can be retried after support resolves the subscription.

## Existing Razorpay subscriptions

New Razorpay checkout is disabled. Keep the backend webhook secret and API
credentials configured securely while existing mandates are active. Signed
webhooks and account-deletion cancellation continue to support those users.
Review and cancel any remaining mandates in Razorpay before retiring these
credentials and the webhook.

## Updates and signing

The GitHub APK checks the public release page for updates. Play builds use
Play updates. Android updates need the same application ID and signing
certificate and a higher version code. Switching channels may require an
uninstall if Play App Signing uses a different certificate. Sync or back up
account data first.
