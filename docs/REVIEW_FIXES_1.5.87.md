# 1.5.87 review fixes

This working snapshot addresses the findings in the 1.5.87 code review.

1. The remote deletion sweep checks the meal and tombstone in a transaction and
   leaves a newly restored cloud meal intact.
2. Failed entitlement lookups return an unavailable response. A failed Play
   refresh with an expired cached period cannot establish that a user is free.
3. Subscription responses are bound to the requesting account and discarded
   after an account change. Admin claim grants also check the account.
4. Preference migration removes a source only after its copy reports success.
5. Razorpay state-changing webhooks retry unresolved owners and failed durable
   writes. Current identifier/UID mappings are supported.
6. Owned profile writes use the authenticated UID. Identifier lookup no longer
   caches stale UIDs, and profile-index reads check the owner.
7. Step persistence snapshots the account and values, serializes writes and
   coalesces superseded snapshots.
8. Completed habits use weekly repeats starting tomorrow. The included Android
   notification plugin patch preserves the first future occurrence.
9. Resume reloads habits even during the alarm-rearm cooldown.
10. An explicit Health Connect request includes missing permission types.
11. Health fallback combines separate intervals and deduplicates overlapping
    source activity. It remains an estimate when platform aggregation is absent.
12. Diet fields carry edit times and are compared in a Firestore transaction.
    Cross-device ordering depends on device clocks.
13. This source snapshot includes the Firebase Admin hotfix from backend base
    `b2d490d` along with the local fixes. The original release binaries do not
    contain these changes.

Android notification delivery, Health Connect permissions, real multi-device
sync and live payment webhooks still require device or service verification.
The Android plugin patch must be reviewed when upgrading the plugin.
