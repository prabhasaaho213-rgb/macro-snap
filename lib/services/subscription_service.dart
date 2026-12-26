import 'dart:async';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'auth_http.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'account_partition.dart';
import 'crash_reporting.dart';
import 'meal_store.dart';
import 'gemini_service.dart';
import 'sync_status_service.dart';

/// Central reactive store for the Pro subscription flag.
///
/// Replaces ad-hoc `prefs.getBool('subscribed')` reads scattered across
/// screens and services. Screens read [isSubscribed] / [subscribedAt] and can
/// listen for changes so an activation (Razorpay, UPI verification, server
/// poll) immediately updates every open screen.
class SubscriptionService extends ChangeNotifier {
  SubscriptionService._();
  static final SubscriptionService instance = SubscriptionService._();

  static const String _subscribedKey = 'subscribed';

  /// Which account the device-level Pro flag belongs to. The flag itself is a
  /// single boolean in device prefs, so without this a second Google account
  /// signing in on the same phone inherited the first one's Pro until some
  /// server check happened to run — and kept it forever if it never did.
  static const String _subscribedOwnerKey = 'subscribed_owner';
  static const String _subscribedAtKey = 'subscribed_at';

  // Was the free-trial end marker; the trial no longer exists, so the key
  // is only ever REMOVED below — never read or written again.
  static const String _trialEndsAtKey = 'trial_ends_at';

  /// ISO end date of a previously server-granted, time-limited Pro window.
  /// Display-only: the server decides, this only mirrors the date it reported.
  static const String _proUntilKey = 'pro_until';

  /// Test seam: replaces the Firebase token lookup so the admin path can be
  /// exercised without a signed-in Firebase session (the test harness has no
  /// Firebase app). Never set in production code.
  @visibleForTesting
  static Future<bool> Function()? adminCheckOverride;

  bool _subscribed = false;
  bool _paid = false;
  String? _subscribedAt;
  String? _proUntil;

  /// True while the account has an active paid subscription or a previously
  /// granted time-limited Pro window.
  bool get isPaid => _paid;

  /// True while this account is Pro *right now*.
  ///
  /// This is read on every screen build, so it evaluates the stored dates
  /// itself instead of trusting the flag computed in [load]. A time-limited
  /// window that ends while the app is open used to keep showing Pro until
  /// the next restart.
  bool get isSubscribed => isSubscribedAt(DateTime.now());

  /// Synchronous Pro truth for code that cannot await a gate.
  ///
  /// [isSubscribed] is the persisted paid/time-limited grant flag; the admin's lifetime
  /// Pro arrives as a Firebase claim ([adminKnown]) and is applied
  /// asynchronously. Anything that must decide *now* — the step ceiling, the
  /// step-goal chips, a Pro badge — has to honour both, or the owner is treated
  /// as a free user until the claim check finishes.
  bool get isPro => isSubscribed || _adminKnown == true;

  /// [now] is injectable so the expiry rules can be tested without waiting for
  /// a month to pass.
  bool isSubscribedAt(DateTime now) {
    if (!_subscribed) return false;
    // The admin's lifetime grant has no end date.
    if (_subscribedAt == _lifetimeDate) return true;
    if (_paid) return true;
    final until = _proUntil == null ? null : DateTime.tryParse(_proUntil!);
    if (until != null && !now.isBefore(until)) return false;
    return true;
  }

  String? get subscribedAt => _subscribedAt;

  /// ISO end date of the current time-limited Pro window, as last
  /// reported by the server. Null for plain paid Pro (no end date).
  String? get proUntil => _proUntil;

  StreamSubscription<User?>? _authSub;

  /// True when the signed-in account carries the `admin` custom claim. The
  /// admin gets a permanent, free Pro subscription.
  ///
  /// This used to compare a locally stored email against a hardcoded constant.
  /// That put the trust in the client: the address lives in SharedPreferences,
  /// so a rooted device (or a one-line edit) granted free Pro, and the owner's
  /// personal address shipped inside the app. The privilege is now a Firebase
  /// custom claim set by the backend with the Admin SDK — the same claim
  /// `firestore.rules` checks, so the client cannot mint it.
  /// True once this process has read the claim from a FRESH token.
  ///
  /// An ID token is cached for up to an hour, and the backend mints the claim
  /// on its first request — so reading the cache meant the owner sat on the
  /// free tier until the token happened to turn over, or until they signed out
  /// and back in. One forced refresh per process is enough to pick the claim
  /// up on the next launch.
  bool _claimsRefreshed = false;

  Future<bool> isAdmin() async => await _adminClaim() ?? false;

  /// The last admin answer this process got, for a first frame that already
  /// knows it (null until the claim has been read once). Screens seed their
  /// Pro badge from this so the owner does not see "Free" then "Lifetime
  /// Pro" on every visit after the first.
  bool? _adminKnown;
  bool? get adminKnown => _adminKnown;

  /// The admin claim in three states: true, false, or null when it cannot be
  /// read yet.
  ///
  /// [load] must be able to tell "this account is not the admin" from "we
  /// could not ask". Treating the second as the first stripped the owner's
  /// lifetime grant at launch — before Firebase restored the session, or after
  /// a token refresh that failed — and re-granted it a moment later. On screen
  /// that read as the Pro badge flickering between Unlimited and the free
  /// count, and as the Guru button briefly locking.
  Future<bool?> _adminClaim() async {
    final override = adminCheckOverride;
    if (override != null) {
      final known = await override();
      _adminKnown = known;
      return known;
    }
    // No Firebase app at all (unit tests, or a build without Firebase): the
    // claim cannot be read, and that is not an error worth reporting.
    if (Firebase.apps.isEmpty) return null;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    bool sameUser() => FirebaseAuth.instance.currentUser?.uid == user.uid;

    final fresh = !_claimsRefreshed;
    try {
      final token = await user.getIdTokenResult(fresh);
      if (!sameUser()) return null;
      _claimsRefreshed = true;
      final known = token.claims?['admin'] == true;
      _adminKnown = known;
      return known;
    } catch (e, st) {
      // A failed refresh (offline, or the app just launched) must not cost the
      // owner their Pro: fall back to whatever the cached token says.
      if (fresh) {
        try {
          final cached = await user.getIdTokenResult(false);
          if (!sameUser()) return null;
          _claimsRefreshed = true;
          final known = cached.claims?['admin'] == true;
          _adminKnown = known;
          return known;
        } catch (e2, st2) {
          logError('SubscriptionService.isAdmin(cached)', e2, st2);
        }
      } else {
        logError('SubscriptionService.isAdmin', e, st);
      }
      // Unknown, not "no": callers that gate access still treat null as false
      // ([isAdmin]), but a persisted grant is not destroyed on a guess.
      return null;
    }
  }

  /// Whether we already know who is signed in.
  ///
  /// Firebase restores the session asynchronously, so [load] can run before
  /// `currentUser` exists. Stripping the lifetime marker at that moment would
  /// punish the admin for being first, so the strip waits for an identity.
  Future<bool> _identityKnown() async {
    try {
      if (FirebaseAuth.instance.currentUser != null) return true;
    } catch (e, st) {
      logError('SubscriptionService._identityKnown', e, st);
    }
    final p = await SharedPreferences.getInstance();
    return (p.getString('email') ?? '').isNotEmpty ||
        AccountPartition.activeFromPrefs(p).isNotEmpty;
  }

  /// Re-checks the admin claim whenever the signed-in account changes.
  ///
  /// Without this, [load] (which runs before Firebase restores the session)
  /// would never see the claim, and the admin would sit on the free tier until
  /// the next cold start. It also re-evaluates on sign-out and on a different
  /// account signing in, which is when a leaked lifetime marker must go away.
  void bindAuth() {
    if (_authSub != null) return;
    try {
      _authSub = FirebaseAuth.instance.authStateChanges().listen(
        (_) {
          // A different account has its own token, so the next read is fresh
          // again — a stale cached claim from the previous user must not be
          // what decides the new one's Pro.
          _claimsRefreshed = false;
          _adminKnown = null;
          unawaited(refreshAdminState());
        },
        onError: (Object e, StackTrace st) =>
            logError('SubscriptionService.bindAuth', e, st),
      );
    } catch (e, st) {
      // No Firebase app (tests) — nothing to bind to.
      logError('SubscriptionService.bindAuth', e, st);
    }
  }

  /// Applies the current claim: grant lifetime Pro to the admin, otherwise let
  /// [load] strip a marker that no longer belongs to this account.
  Future<void> refreshAdminState() async {
    final prefs = await SharedPreferences.getInstance();
    final account = AccountPartition.activeFromPrefs(prefs);
    final admin = await isAdmin();
    if (AccountPartition.activeFromPrefs(prefs) != account) return;
    if (admin) {
      await _ensureAdminGrant(expectedAccount: account);
    } else {
      await load();
    }
  }

  /// Idempotent: grants the lifetime marker only when it isn't already set.
  Future<void> _ensureAdminGrant({String? expectedAccount}) async {
    final p = await SharedPreferences.getInstance();
    if (expectedAccount != null &&
        AccountPartition.activeFromPrefs(p) != expectedAccount) {
      return;
    }
    if (_subscribed && p.getString(_subscribedAtKey) == _lifetimeDate) return;
    await _grantLifetimeAdmin(expectedAccount: expectedAccount);
  }

  /// Pro truth for paywall GATES: Pro right now (paid, a time-limited grant, or
  /// the admin's lifetime grant) OR the `admin` claim.
  ///
  /// Gates await this instead of reading [isSubscribed] bare: a gate decided
  /// before Firebase restores the session (and [refreshAdminState] applies the
  /// grant) is how the owner got asked to subscribe on a Pro-on-launch pass.
  /// The claim read is cached per process, so repeated calls are cheap.
  Future<bool> unlocksPro() async {
    await refreshAdminState();
    return isSubscribed || await isAdmin();
  }

  /// Loads the persisted flag. Called once at app startup, but safe to call
  /// again — re-reads prefs and only notifies when the value changed.
  ///
  /// Admin override: the owner's `admin` claim always yields Pro, for free,
  /// forever. Non-admin guard: a persisted lifetime grant (the `1900` marker)
  /// must never transfer to another user who signs in on the same device, so
  /// it is cleared once we know the current user is not the admin.
  Future<void> load({bool resolveAdmin = true}) async {
    final p = await SharedPreferences.getInstance();
    var subscribed = p.getBool(_subscribedKey) ?? false;
    var at = p.getString(_subscribedAtKey);

    // Pro belongs to an account, not to the phone.
    final active = AccountPartition.activeFromPrefs(p);
    final owner = p.getString(_subscribedOwnerKey);
    if (subscribed) {
      if (owner == null) {
        // Installs from before the marker: adopt the current account so no
        // paying user loses Pro to this change.
        await p.setString(_subscribedOwnerKey, active);
      } else if (active.isNotEmpty && owner != active) {
        await p.remove(_subscribedKey);
        await p.remove(_subscribedAtKey);
        await p.remove(_proUntilKey);
        await p.remove(_subscribedOwnerKey);
        subscribed = false;
        at = null;
      }
    }
    final admin = resolveAdmin ? await _adminClaim() : null;
    if (AccountPartition.activeFromPrefs(p) != active) return;
    if (admin == true) {
      // Owner: force lifetime Pro, regardless of any previous paid state.
      if (at != _lifetimeDate) {
        await _grantLifetimeAdmin(expectedAccount: active);
      }
      subscribed = true;
      at = _lifetimeDate;
    } else if (admin == false &&
        at == _lifetimeDate &&
        await _identityKnown()) {
      // A non-owner signed in on a device where the owner granted lifetime
      // Pro — strip the grant so it doesn't leak to them.
      await p.remove(_subscribedAtKey);
      await p.setBool(_subscribedKey, false);
      subscribed = false;
      at = null;
    }

    // ── Free trial REMOVED ──────────────────────────
    // A stale trial marker on this device (an old install, or a previous
    // account) must never show Pro. It is dropped on the first load
    // after updating, whether or not the user is subscribed — the server
    // stopped honouring trials too, so nothing ever re-arms it.
    if (p.getString(_trialEndsAtKey) != null) {
      await p.remove(_trialEndsAtKey);
    }
    // A plain Razorpay-paid subscription never expires on its own. A
    // windowed grant (`pro_until`) is NOT "paid": its
    // expiry must apply, otherwise the window's end date would be dead code
    // (isSubscribedAt short-circuits on _paid before checking pro_until).
    final until = p.getString(_proUntilKey);
    final paid = subscribed && until == null && at != _lifetimeDate;

    if (subscribed != _subscribed ||
        at != _subscribedAt ||
        paid != _paid ||
        until != _proUntil) {
      _subscribed = subscribed;
      _subscribedAt = at;
      _paid = paid;
      _proUntil = until;
      notifyListeners();
    }
  }

  /// Marker timestamp shown for the admin's lifetime subscription.
  static final String _lifetimeDate = '1900-01-01T00:00:00.000';

  Future<void> _grantLifetimeAdmin({String? expectedAccount}) async {
    final p = await SharedPreferences.getInstance();
    bool current() =>
        expectedAccount == null ||
        AccountPartition.activeFromPrefs(p) == expectedAccount;
    if (!current()) return;
    await p.setBool(_subscribedKey, true);
    if (!current()) return;
    await p.setString(_subscribedAtKey, _lifetimeDate);
    if (!current()) return;
    await p.setString(
      _subscribedOwnerKey,
      expectedAccount ?? AccountPartition.activeFromPrefs(p),
    );
    if (!current()) return;
    _subscribed = true;
    _subscribedAt = _lifetimeDate;
    notifyListeners();
    try {
      MealStore.instance.changeNotifier.value++;
    } catch (e, st) {
      logError('SubscriptionService._grantLifetimeAdmin', e, st);
    }
  }

  /// Verifies the paid subscription from **Firestore** — the source of truth
  /// for payments and subscription state after the Phase-3 migration.
  ///
  /// Reads `users/{uid}.subscribed` (written by the backend's Razorpay
  /// webhook/verify via the Admin SDK). Falls back to the legacy
  /// `/subscription/status` backend call when Firestore has no user doc yet
  /// (Phase-1/2 backfill not caught up) or when Firestore is unreachable.
  ///
  /// Called at app startup and after sign-in so a paying user who reinstalls
  /// or switches devices gets Pro restored without opening the subscription
  /// screen. A network failure never deactivates — but a SUCCESSFUL
  /// `subscribed: false` answer is authoritative and clears the saved Pro
  /// flag (trials no longer count as Pro — they are gone), so a cancelled
  /// subscription or an expired time-limited grant stops showing the Pro look
  /// right away.
  Future<void> verifyServerSubscription() async {
    final p = await SharedPreferences.getInstance();
    final accountId = AccountPartition.activeFromPrefs(p);
    final uid = Firebase.apps.isEmpty
        ? null
        : FirebaseAuth.instance.currentUser?.uid;
    bool sameAccount() =>
        AccountPartition.activeFromPrefs(p) == accountId &&
        (uid == null || FirebaseAuth.instance.currentUser?.uid == uid);
    // The admin's lifetime Pro is claim-based; don't let the server override it.
    if (await isAdmin()) {
      if (sameAccount()) await _ensureAdminGrant(expectedAccount: accountId);
      return;
    }

    // Always ask the backend on resume. A cached users/{uid}.subscribed flag
    // cannot distinguish a Play renewal from an expired subscription, while
    // the backend checks the current Play expiry and grants.
    final email = p.getString('email');
    if ((email == null || email.isEmpty) && accountId.isEmpty) {
      return; // Guest — nothing to verify.
    }
    try {
      final uri = Uri.parse('${GeminiService.serverUrl}/subscription/status');
      if (!sameAccount()) return;
      final res = await AuthHttp.get(
        uri,
        expectedUid: uid,
      ).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200 || !sameAccount()) return;
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (data['subscribed'] == true) {
        // Remember the end date of a server-granted time-limited window
        // reward) so Settings can show when Pro ends; null clears a
        // stale one.
        final until = data['pro_until'] is String
            ? data['pro_until'] as String
            : null;
        if (until != null) {
          await p.setString(_proUntilKey, until);
        } else {
          await p.remove(_proUntilKey);
        }
        if (!sameAccount()) return;
        final proUntilChanged = _proUntil != until;
        _proUntil = until;
        _paid = until == null;
        if (!_subscribed) {
          await activate(expectedAccount: accountId);
        } else if (proUntilChanged) {
          notifyListeners();
        }
      } else {
        // The server answered SUCCESSFULLY: this account is free and has
        // no active Pro at all (cancelled subscription, expired time-limited grant
        // window). Non-200 answers return earlier and network errors land
        // in the catch below, so a bad connection never downgrades anyone.
        await _deactivate(expectedAccount: accountId);
      }
    } catch (_) {
      // Offline or server unreachable — keep the local state as-is, but
      // surface the dead backend so the user isn't silently cut off from
      // cloud features (same signal the meal/habit sync uses).
      SyncStatusService.instance.reportFailure('Subscription check failed');
    }
  }

  /// Activates Pro: persists the flag + timestamp, runs the post-activation
  /// side effects (pro reminder notifications + refresh of the meal-store
  /// change notifier so scan counts update), and notifies listeners.
  ///
  /// Centralizing the side effects here removes the duplication that used to
  /// live in the billing service and the subscription screen.
  /// Called only after the backend verifies a Play purchase for this account.
  Future<void> acceptVerifiedPlay(String until) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_proUntilKey, until);
    _proUntil = until;
    _paid = false;
    await activate();
  }

  Future<void> activate({String? expectedAccount}) async {
    final now = DateTime.now().toIso8601String();
    final p = await SharedPreferences.getInstance();
    bool current() =>
        expectedAccount == null ||
        AccountPartition.activeFromPrefs(p) == expectedAccount;
    if (!current()) return;
    await p.setString(_subscribedAtKey, now);
    if (!current()) return;
    await p.setBool(_subscribedKey, true);
    if (!current()) return;
    await p.setString(
      _subscribedOwnerKey,
      expectedAccount ?? AccountPartition.activeFromPrefs(p),
    );
    if (!current()) return;
    _subscribed = true;
    _subscribedAt = now;
    notifyListeners();

    // ── Post-activation side effect (best-effort, never throw) ──
    // Refresh scan counts. Reminder scheduling is NOT here —
    // NotificationService listens to this notifier and applies the plan on
    // every state change.
    try {
      MealStore.instance.changeNotifier.value++;
    } catch (e, st) {
      logError('SubscriptionService.activate', e, st);
    }
  }

  /// Clears the locally saved Pro flag after the server has AUTHORITATIVELY
  /// said the account is free (cancelled subscription, expired time-limited grant
  /// window). Only reached from a successful 200 /subscription/status
  /// answer — network failures keep the local state untouched.
  Future<void> _deactivate({String? expectedAccount}) async {
    if (!_subscribed && _proUntil == null) return;
    final p = await SharedPreferences.getInstance();
    bool current() =>
        expectedAccount == null ||
        AccountPartition.activeFromPrefs(p) == expectedAccount;
    if (!current()) return;
    await p.remove(_subscribedKey);
    if (!current()) return;
    await p.remove(_subscribedAtKey);
    if (!current()) return;
    await p.remove(_proUntilKey);
    if (!current()) return;
    await p.remove(_subscribedOwnerKey);
    if (!current()) return;
    _subscribed = false;
    _paid = false;
    _subscribedAt = null;
    _proUntil = null;
    notifyListeners();

    // Same side effect as activate(): scan counts and the Pro-only
    // notification plan must refresh down to the free tier.
    try {
      MealStore.instance.changeNotifier.value++;
    } catch (e, st) {
      logError('SubscriptionService._deactivate', e, st);
    }
  }
}
