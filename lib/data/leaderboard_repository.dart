import 'package:flutter/foundation.dart';

import '../services/leaderboard_remote.dart';
import '../services/leaderboard_service.dart';

/// Local score and participation state exposed to the leaderboard screen.
abstract interface class LeaderboardState implements Listenable {
  bool get optIn;
  bool get hasLocation;
  String? get stateKey;
  String? get district;
  int get todayPoints;
  int get weekPoints;
  int get activeStreak;
  List<({DateTime date, DayPoints points})> get currentWeek;
  DayPoints dayPoints(DateTime day);
  Future<void> load();
  Future<void> sync();
  Future<void> setProfile({
    required bool optIn,
    String? stateKey,
    String? district,
  });
}

class LocalLeaderboardState implements LeaderboardState {
  const LocalLeaderboardState();

  LeaderboardService get _service => LeaderboardService.instance;

  @override
  bool get optIn => _service.optIn;
  @override
  bool get hasLocation => _service.hasLocation;
  @override
  String? get stateKey => _service.stateKey;
  @override
  String? get district => _service.district;
  @override
  int get todayPoints => _service.todayPoints;
  @override
  int get weekPoints => _service.weekPoints;
  @override
  int get activeStreak => _service.activeStreak;
  @override
  List<({DateTime date, DayPoints points})> get currentWeek =>
      _service.currentWeek;
  @override
  DayPoints dayPoints(DateTime day) => _service.dayPoints(day);
  @override
  Future<void> load() => _service.load();
  @override
  Future<void> sync() => _service.sync();
  @override
  Future<void> setProfile({
    required bool optIn,
    String? stateKey,
    String? district,
  }) =>
      _service.setProfile(optIn: optIn, stateKey: stateKey, district: district);
  @override
  void addListener(VoidCallback listener) => _service.addListener(listener);
  @override
  void removeListener(VoidCallback listener) =>
      _service.removeListener(listener);
}

/// Remote boards and publishing, separated from the leaderboard UI.
abstract interface class LeaderboardRepository {
  bool get canJoin;
  Future<bool> restoreFromServer();
  Future<LeaderboardSyncResult?> syncWithServer();
  Future<bool> leaveOnServer();
  Future<LeaderboardBoard?> cachedBoard({
    required String week,
    required LeaderboardScope scope,
    String? stateKey,
    String? districtKey,
  });
  Future<void> cacheBoard({
    required String week,
    required LeaderboardScope scope,
    required LeaderboardBoard board,
    String? stateKey,
    String? districtKey,
  });
  Stream<LeaderboardBoard> watch({
    required String week,
    required LeaderboardScope scope,
    String? stateKey,
    String? districtKey,
    int limit = LeaderboardRemote.boardLimit,
  });
}

class RemoteLeaderboardRepository implements LeaderboardRepository {
  const RemoteLeaderboardRepository();

  LeaderboardRemote get _remote => LeaderboardRemote.instance;

  @override
  bool get canJoin => _remote.canJoin;

  @override
  Future<bool> restoreFromServer() => _remote.restoreFromServer();

  @override
  Future<LeaderboardSyncResult?> syncWithServer() => _remote.syncWithServer();

  @override
  Future<bool> leaveOnServer() => _remote.leaveOnServer();

  @override
  Future<LeaderboardBoard?> cachedBoard({
    required String week,
    required LeaderboardScope scope,
    String? stateKey,
    String? districtKey,
  }) => _remote.cachedBoard(
    week: week,
    scope: scope,
    stateKey: stateKey,
    districtKey: districtKey,
  );

  @override
  Future<void> cacheBoard({
    required String week,
    required LeaderboardScope scope,
    required LeaderboardBoard board,
    String? stateKey,
    String? districtKey,
  }) => _remote.cacheBoard(
    week: week,
    scope: scope,
    board: board,
    stateKey: stateKey,
    districtKey: districtKey,
  );

  @override
  Stream<LeaderboardBoard> watch({
    required String week,
    required LeaderboardScope scope,
    String? stateKey,
    String? districtKey,
    int limit = LeaderboardRemote.boardLimit,
  }) => _remote.watch(
    week: week,
    scope: scope,
    stateKey: stateKey,
    districtKey: districtKey,
    limit: limit,
  );
}
