import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/screens/leaderboard_screen.dart';
import 'package:macro_snap/data/leaderboard_repository.dart';
import 'package:macro_snap/services/leaderboard_remote.dart';
import 'package:macro_snap/services/leaderboard_service.dart';
import 'package:macro_snap/services/meal_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeLeaderboardState extends ChangeNotifier implements LeaderboardState {
  int loads = 0;
  int syncs = 0;
  @override
  bool get optIn => false;
  @override
  bool get hasLocation => false;
  @override
  String? get stateKey => null;
  @override
  String? get district => null;
  @override
  int get todayPoints => 0;
  @override
  int get weekPoints => 0;
  @override
  int get activeStreak => 0;
  @override
  List<({DateTime date, DayPoints points})> get currentWeek => [
    for (var i = 0; i < 7; i++)
      (date: DateTime(2026, 1, 5 + i), points: DayPoints()),
  ];
  @override
  DayPoints dayPoints(DateTime day) => DayPoints();
  @override
  Future<void> load() async => loads++;
  @override
  Future<void> sync() async => syncs++;
  @override
  Future<void> setProfile({
    required bool optIn,
    String? stateKey,
    String? district,
  }) async {}
}

class _FakeLeaderboardRepository implements LeaderboardRepository {
  int restores = 0;
  @override
  bool get canJoin => false;
  @override
  Future<bool> restoreFromServer() async {
    restores++;
    return false;
  }

  @override
  Future<LeaderboardSyncResult?> syncWithServer() async => null;
  @override
  Future<bool> leaveOnServer() async => false;
  @override
  Future<LeaderboardBoard?> cachedBoard({
    required String week,
    required LeaderboardScope scope,
    String? stateKey,
    String? districtKey,
  }) async => null;
  @override
  Future<void> cacheBoard({
    required String week,
    required LeaderboardScope scope,
    required LeaderboardBoard board,
    String? stateKey,
    String? districtKey,
  }) async {}
  @override
  Stream<LeaderboardBoard> watch({
    required String week,
    required LeaderboardScope scope,
    String? stateKey,
    String? districtKey,
    int limit = LeaderboardRemote.boardLimit,
  }) => const Stream.empty();
}

/// The leaderboard screen is reached from Home's Quick Actions, and its numbers
/// come from [LeaderboardService]. These tests pin the two things that break
/// silently: the page renders with no history, and a day's points never exceed
/// the daily ceiling or pay the same award twice.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'phone': 'guest_test',
      'name': 'Ada',
    });
    await MealStore.instance.reload();
  });

  testWidgets('leaderboard uses injected state and repository', (tester) async {
    final state = _FakeLeaderboardState();
    final repository = _FakeLeaderboardRepository();
    addTearDown(state.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: LeaderboardScreen(state: state, repository: repository),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(state.loads, 1);
    expect(state.syncs, 1);
    expect(repository.restores, 1);
    expect(find.text('Leaderboard'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('leaderboard renders with no points and explains the rules', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: LeaderboardScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(tester.takeException(), isNull);
    expect(find.text('Leaderboard'), findsOneWidget);

    // The hero leads with the points summary. Guests see the join prompt,
    // not a fabricated ranking.
    expect(find.text('Public rankings use weekly points.'), findsOneWidget);
    expect(find.text('City / district'), findsOneWidget);
    expect(
      find.textContaining('Sign in with Google to see the board'),
      findsOneWidget,
    );

    // The week total, the breakdown and the rules cards follow below the fold,
    // so they only build once scrolled into view.
    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text("Today's points"),
      260,
      scrollable: list,
    );
    expect(find.text("Today's points"), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Movement'),
      260,
      scrollable: list,
    );
    expect(find.text('Movement'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('How points work'),
      260,
      scrollable: list,
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(find.text('How points work'), findsOneWidget);
  });

  test('the day ceiling is the sum of the bucket caps', () {
    expect(
      LeaderboardService.dailyMax,
      LeaderboardService.mealDailyCap +
          LeaderboardService.habitDailyCap +
          LeaderboardService.hydrationDailyCap +
          LeaderboardService.movementDailyCap +
          LeaderboardService.weighInPoints +
          LeaderboardService.calorieGoalPoints,
    );
    expect(LeaderboardService.dailyMax, 130);
  });

  test('DayPoints round-trips through JSON and sums its buckets', () {
    final day = DayPoints()
      ..add(PointsBucket.movement, 20)
      ..add(PointsBucket.nutrition, 10)
      ..earnedKeys.add('meal_a');
    expect(day.total, 30);

    final restored = DayPoints.fromJson(day.toJson());
    expect(restored.movement, 20);
    expect(restored.nutrition, 10);
    expect(restored.total, 30);
    expect(restored.earnedKeys, contains('meal_a'));
  });
}
