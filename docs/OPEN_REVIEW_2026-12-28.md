# MacroSnap consolidated code review

## Verified in the current working tree

- Admin access checks return an indeterminate result on network errors and keep
  the current state. An explicit server denial still unmounts the Admin tab.
  This is intentional so revoked access cannot leave sensitive UI mounted.
- Vercel already sets Express trust proxy to one hop when VERCEL=1. Direct
  hosting does not trust arbitrary forwarded headers. Configure trusted hops
  for any different deployment topology.
- Barcode lookups charge only after a product is found or manual entry is
  completed. Missing products do not use the daily allowance.
- The text-meal screen retains a per-gram basis while changing portions. Display
  rounding is not fed back into that basis unless the user edits a value.
- Backend routes have already been separated into feature modules under
  `backend/routes/`; the old 4,600-line split recommendation is obsolete.

## Local fixes after 1.5.93

- A failed or cancelled unknown-barcode lookup no longer repeatedly opens
  manual entry for the same code. Retry explicitly or scan a different code.
- A new leaderboard week starts with zero district moves. A failed metadata
  read no longer silently bypasses the move limit or old-board cleanup.
  Board and membership changes are committed together in a batch.
- Existing prior-week rows can be refreshed by late syncs throughout the
  following week. Closed-week points are preserved when client-only facts
  are absent; an explicit moderation reset still takes precedence.

These are working-tree changes. They have not been deployed or included in a
new APK, AAB or release ZIP by this review.

## Verification

- Backend lint passed and all 277 backend tests passed locally.
- Flutter analyze and the barcode lookup tests passed locally. Device camera
  behavior and a full Flutter test run remain release checks.
- The npm registry audit reported 15 moderate advisories including development
  dependencies and 8 with `--omit=dev`. No high or critical advisories were
  reported. Suggested fixes include major Firebase Admin / Firebase Tools
  changes. Evaluate upstream releases and test migrations before upgrading.
  Do not use `npm audit fix --force` blindly.

## Release checks

Verify old and new district rows, week rollover, late Sunday logs, leave/rejoin,
and barcode retries on a device. Deploy the matching backend before shipping
client changes. Verify live billing and admin authorization separately.
