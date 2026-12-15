import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/services/health_service.dart';

class _FakeHealthService implements HealthStatusSource {
  HealthAvailability availability = HealthAvailability.available;
  HealthAccess access = const HealthAccess(steps: true);
  Object? availabilityError;
  Object? accessError;

  @override
  Future<HealthAvailability> checkAvailability() async {
    if (availabilityError case final error?) throw error;
    return availability;
  }

  @override
  Future<HealthAccess> checkAccess() async {
    if (accessError case final error?) throw error;
    return access;
  }
}

class _RacingHealthService implements HealthStatusSource {
  final Completer<HealthAvailability> firstAvailability = Completer();
  int availabilityCalls = 0;

  @override
  Future<HealthAvailability> checkAvailability() {
    if (availabilityCalls++ == 0) return firstAvailability.future;
    return Future.value(HealthAvailability.available);
  }

  @override
  Future<HealthAccess> checkAccess() async => const HealthAccess(steps: true);
}

void main() {
  test(
    'a later available result refreshes a cached unavailable state',
    () async {
      final health = _FakeHealthService()
        ..availability = HealthAvailability.available
        ..access = const HealthAccess(steps: true);
      const previous = HealthConnectionStatus(
        availability: HealthAvailability.unavailable,
        readPermission: false,
      );

      final refreshed = await HealthConnectionStatus.refresh(previous, health);

      expect(refreshed.availability, HealthAvailability.available);
      expect(refreshed.hasReadPermission, isTrue);
    },
  );

  test('an availability error preserves the last known connection', () async {
    final health = _FakeHealthService()
      ..availabilityError = StateError('temporary platform error');
    const previous = HealthConnectionStatus(
      availability: HealthAvailability.available,
      readPermission: true,
    );

    final refreshed = await HealthConnectionStatus.refresh(previous, health);

    expect(refreshed, previous);
  });

  test('a permission error preserves the last known grant', () async {
    final health = _FakeHealthService()
      ..accessError = StateError('temporary permission query error');
    const previous = HealthConnectionStatus(
      availability: HealthAvailability.available,
      readPermission: true,
    );

    final refreshed = await HealthConnectionStatus.refresh(previous, health);

    expect(refreshed.availability, HealthAvailability.available);
    expect(refreshed.hasReadPermission, isTrue);
  });

  test(
    'partial permission-query failures do not immediately clear a grant',
    () async {
      final health = _FakeHealthService()
        ..access = const HealthAccess(
          steps: false,
          activeEnergy: null,
          totalEnergy: false,
        );
      const previous = HealthConnectionStatus(
        availability: HealthAvailability.available,
        readPermission: true,
      );

      final refreshed = await HealthConnectionStatus.refresh(previous, health);

      expect(refreshed.hasReadPermission, isTrue);
      expect(refreshed.inconclusiveAccessChecks, 1);
    },
  );

  test('repeated ambiguous denials eventually detect revocation', () async {
    final health = _FakeHealthService()
      ..access = const HealthAccess(
        steps: false,
        activeEnergy: null,
        totalEnergy: false,
      );
    final monitor = HealthConnectionMonitor(
      health,
      initial: const HealthConnectionStatus(
        availability: HealthAvailability.available,
        readPermission: true,
      ),
    );

    final first = await monitor.refresh(force: true);
    expect(first.hasReadPermission, isTrue);
    expect(first.inconclusiveAccessChecks, 1);

    final second = await monitor.refresh(force: true);
    expect(second.hasReadPermission, isTrue);
    expect(second.inconclusiveAccessChecks, 2);

    final third = await monitor.refresh(force: true);
    expect(third.hasReadPermission, isFalse);
    expect(third.inconclusiveAccessChecks, 0);
  });

  test(
    'a forced newer refresh wins when an older result completes last',
    () async {
      final health = _RacingHealthService();
      final monitor = HealthConnectionMonitor(
        health,
        initial: const HealthConnectionStatus(
          availability: HealthAvailability.unavailable,
          readPermission: false,
        ),
      );

      final olderRefresh = monitor.refresh();
      await Future<void>.delayed(Duration.zero);
      expect(health.availabilityCalls, 1);

      final newerRefresh = monitor.refresh(force: true);
      final newerResult = await newerRefresh;
      expect(newerResult.available, isTrue);
      expect(newerResult.hasReadPermission, isTrue);

      health.firstAvailability.complete(HealthAvailability.unavailable);
      final olderResult = await olderRefresh;
      expect(olderResult, newerResult);
      expect(monitor.status, newerResult);
    },
  );

  test('only a confirmed all-denied result clears the grant', () async {
    final health = _FakeHealthService()
      ..access = const HealthAccess(
        steps: false,
        activeEnergy: false,
        totalEnergy: false,
      );
    const previous = HealthConnectionStatus(
      availability: HealthAvailability.available,
      readPermission: true,
    );

    final refreshed = await HealthConnectionStatus.refresh(previous, health);

    expect(refreshed.availability, HealthAvailability.available);
    expect(refreshed.hasReadPermission, isFalse);
  });
}
