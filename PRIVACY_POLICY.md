# Privacy Policy for MacroSnap

**Last updated: December 15, 2026**

## Data Collection
MacroSnap collects only the data needed to run the app:

- **Account information** — sign in with Google or an email address and password through Firebase Authentication. Email accounts must verify their address. Firebase manages credentials; MacroSnap does not store your password on its own server.
- **Meal, habit and diet data** — meals, nutrition targets, habit trackers, streak days, water logs and diet preferences. Stored on your device and synced to Cloud Firestore while you are signed in, so your data can be restored after reinstalling or switching devices. Sync runs when the app opens or resumes and retries offline changes when a connection is available. Independent meal and habit records are merged; when the same record is edited on multiple devices, the latest recorded edit wins. Water entries merge by day, with the latest edit for that day winning. This is periodic sync, not an always-on live feed, so a change made on another device appears after the app next opens or resumes.
- **Leaderboard (optional)** — if you join the Weekly Leaderboard, your chosen display name, your selected country and local area and your weekly points are visible to other signed-in users in the same area. Your meals, weight, photos and habits are never shown there. Points are derived from activity you already log (meals, habits, water, weigh-ins and your step totals) and are stored per week.
- **Health and fitness data (optional)** — only if you grant the permission, the app reads step counts and active-calorie totals from Health Connect on Android (or Apple Health on iOS) to show your movement and count it towards habits and leaderboard points. The raw health records stay on your device; only per-day step totals are uploaded to your account so a reinstall can restore them. You can revoke the permission at any time in system settings, and the app keeps working without it. The phone's own step sensor is also used and needs no health permission.
- **AI assistant messages** — messages you send to Guru, the in-app nutrition assistant, are forwarded to Google Gemini AI to generate a reply. Along with the last few messages, a summary of your own logged data (today's meals and macro totals, nutrition targets, habit progress, water intake and your display name) is included so Guru can answer questions about your day. Your email address is not included in that summary.
- **Subscription status** — Google Play handles new Play purchases. We receive purchase tokens, product and subscription status to verify access. Existing Razorpay subscriptions may still be managed through Razorpay. We do not receive card or banking details.
- **App usage counters** — anonymous interaction counts (for example, how often each tab is opened) stored against your account, used only to decide which interface layout works better. They contain no content and no location.
- **Crash reports** — if the app crashes, a technical report (stack trace, device model, app version) is sent to Google Firebase Crashlytics so the bug can be fixed. Release builds only; it never contains your meals, photos or messages.
- **Friends League invite links** — if you open or join a private league through an invite link, the invite code is used to find the league and show its members your chosen display name and league activity. This is separate from the app-sharing link in Settings; app sharing does not grant Pro or track a subscription reward.

## Optional AI coaching and plans

Before using Guru or AI meal plans, you can choose whether to send relevant profile, nutrition, activity information and messages to Google Gemini through our backend. You can withdraw this choice in Settings → Privacy choices.

## Camera & Photos

AI meal-photo scans and typed estimates require Pro access and share 8 uses per IST calendar day, including rechecks. Barcode database lookups require Pro and do not use AI scans. Guru is limited to 3 chats per day and AI diet plans to 4 per month. The app uses your camera and photo gallery to analyse food you are logging. With your permission, a photo you take or pick is sent through our backend to Google Gemini AI for analysis. Typed meal descriptions are also sent when you request an AI estimate. You can decline and log nutrition manually, or withdraw this choice in Settings → Privacy choices. Your device speech service may process audio online when you choose voice input. The app keeps up to 50 recent successful scan results on your device for direct logging, including results you did not log. Scan history contains nutrition and item details, without the scan photo, and is removed from this device when you delete your account. Logged meal photos follow the local retention rule below.

A local copy lets the meal card show what you ate. The current default retention is 24 hours. A longer preference saved by an older app version may remain active on an existing install:

- Photos older than the active retention period are deleted automatically.

**Automatic meal photo backup.** For signed-in accounts, MacroSnap backs up logged meal photos in Cloud Firestore only when you enable it, including photos still available on the device. This backup is available to free and Pro accounts; it is not a Pro entitlement. The server resizes the photos and removes embedded metadata before storage. You can stop future uploads in Settings under **Back up meal photos**. Turning this off does not remove existing cloud copies. Delete the meal or account to remove associated cloud copies. Deleting a meal queues deletion of its cloud photo. Deleting the account removes its cloud photos.

We use meal photos for the analysis and optional backup described above. Google processes requests under the applicable service terms.

## Third-Party Services
MacroSnap uses:
- **Google Firebase** – Authentication and cloud data storage (Firestore)
- **Google Gemini AI** – Food recognition, diet plans and the nutrition assistant
- **Google Play** – Subscription billing for Play purchases
- **Razorpay** – Existing subscriptions purchased through Razorpay
- **Open Food Facts and USDA FoodData Central** – Product lookup data

## How long we keep things

- Meals, habits, weight and diet data: until you delete them, or delete your account.
- Guru conversations: the newest 24 saved messages are kept on your device and backed up to your signed-in account. They can be restored after a reinstall and are used to build context for your next question.
- Meal photos: 24 hours by default; an older saved retention preference may extend this on an existing install. A pending upload can keep its photo on the device until the app finishes backing it up. Cloud copies are retained until the associated meal or account is deleted.
- Crash reports: retained by Firebase Crashlytics for 90 days.
- **Legacy deletion record: a one-way fingerprint.** When you delete your account, a keyed hash (HMAC) of your sign-in identifier and the deletion date may be retained. It cannot be turned back into your identifier without a secret key held only by the server. It holds no meals, habits, name, photos, history or subscription state, and the app cannot read it. This is a legacy record from an earlier subscription offer; there is no current ₹1 offer. It stops counting after 24 months, but physical cleanup runs only during a later account deletion, so it may remain stored longer. You can ask us to erase the record sooner (see Your Rights).

## Your Rights

You can export your account data in Settings. Depending on your location, you may request access, correction, deletion, or applicable opt-outs under privacy laws such as GDPR or CCPA. Use Privacy requests in the app or email macrosnap7@gmail.com directly. You do not need to sign in to request an opt-out. An email draft must be sent by you to submit the request.

You can delete your account and associated data at any time from **Settings → Delete Account** in the app. That removes your cloud data, your photos, your subscription record and your local data on this device, and it cannot be undone. The only thing kept is the fingerprint-only deletion record described under "How long we keep things" — and that is erasable on request too. You can use the support contact shown on the MacroSnap Google Play store listing to ask what we hold about you, or to have it corrected or erased; we answer within 30 days.

## Contact
For questions or data requests, email macrosnap7@gmail.com. You can also prepare a privacy request from the sign-in screen or Settings.
