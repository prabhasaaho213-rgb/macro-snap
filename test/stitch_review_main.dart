// Review-only Android entrypoint. Build with:
// flutter build apk --debug --no-pub -t test/stitch_review_main.dart
//
// It opens native screens without Google sign-in so their layouts can be
// compared against Stitch on an emulator. The production main.dart is intact.
import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:macro_snap/core/theme.dart';
import 'package:macro_snap/models/diet_profile.dart';
import 'package:macro_snap/models/habit.dart';
import 'package:macro_snap/screens/activity_analysis_screen.dart';
import 'package:macro_snap/screens/admin_dashboard_screen.dart';
import 'package:macro_snap/screens/barcode_scan_screen.dart';
import 'package:macro_snap/screens/bmi_screen.dart';
import 'package:macro_snap/screens/chat_screen.dart';
import 'package:macro_snap/screens/diet_plan_screen.dart';
import 'package:macro_snap/screens/friends_league_screen.dart';
import 'package:macro_snap/screens/habit_editor_screen.dart';
import 'package:macro_snap/screens/habits_tab.dart';
import 'package:macro_snap/screens/health_dashboard_screen.dart';
import 'package:macro_snap/screens/home_screen.dart';
import 'package:macro_snap/screens/leaderboard_screen.dart';
import 'package:macro_snap/screens/manual_barcode_entry_screen.dart';
import 'package:macro_snap/screens/profile_screen.dart';
import 'package:macro_snap/screens/recent_foods_screen.dart';
import 'package:macro_snap/screens/referral_screen.dart';
import 'package:macro_snap/screens/result_screen.dart';
import 'package:macro_snap/screens/scan_history_screen.dart';
import 'package:macro_snap/screens/scan_screen.dart';
import 'package:macro_snap/screens/settings_screen.dart';
import 'package:macro_snap/screens/subscription_screen.dart';
import 'package:macro_snap/screens/updates_screen.dart';
import 'package:macro_snap/services/auth_http.dart';
import 'package:macro_snap/services/barcode_db.dart';
import 'package:macro_snap/services/currency_service.dart';
import 'package:macro_snap/services/habit_store.dart';
import 'package:macro_snap/services/gemini_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Match the exported Pro sample: an Indian account eligible for the ₹1
  // intro offer. This is review-only state and never enters production data.
  SharedPreferences.setMockInitialValues({
    'phone': '+919999999999',
    'referral_code_guest': 'MACRO-AARAV9',
    CurrencyService.marketPrefKey: 'IN',
  });
  try {
    await Firebase.initializeApp();
  } catch (_) {
    // Screens that support guests can still be inspected offline.
  }
  AuthHttp.client = MockClient((request) async {
    if (request.url.path == '/me/payment/status') {
      return http.Response(
        jsonEncode({'intro_eligible': true, 'subscribed': false}),
        200,
      );
    }
    if (request.url.path == '/admin/dashboard') {
      return http.Response(
        jsonEncode({
          'activeDays': 30,
          'googlePlay': {'activeUsers': 23, 'freeUsers': 42, 'proUsers': 8},
          'grossRevenuePaise': 5150,
          'recordedPayments': 3,
          'activeSubscribers': 7,
          'activeProUsers': 8,
          'asOf': '2026-12-07T05:00:00Z',
          'playConsole': {
            'asOf': '2026-12-06',
            'totals': {'1m': 10, '3m': 24, '6m': 38, 'lifetime': 50},
          },
          'periods': {
            '1m': {'grossRevenuePaise': 5150, 'recordedPayments': 3},
            '3m': {'grossRevenuePaise': 7300, 'recordedPayments': 5},
            '6m': {'grossRevenuePaise': 9400, 'recordedPayments': 7},
            'lifetime': {'grossRevenuePaise': 12000, 'recordedPayments': 9},
          },
        }),
        200,
      );
    }
    if (request.url.path == '/admin/alerts') {
      return http.Response(jsonEncode({'alerts': <Object>[]}), 200);
    }
    return http.Response('{}', 404);
  });
  await CurrencyService.instance.refresh();
  runApp(const _ReviewApp());
}

Future<void> _seedReviewData() async {
  userNameNotifier.value = 'Aarav';
  await DietPlanService.instance.load(restoreCloud: false);
  await DietPlanService.instance.save(
    DietProfile(
      weightKg: 72.4,
      heightCm: 176,
      age: 25,
      gender: Gender.male,
      goal: Goal.maintain,
      activity: ActivityLevel.sedentary,
      diet: DietPreference.vegetarian,
      avatar: '😎',
    ),
  );
  final reviewPrefs = await SharedPreferences.getInstance();
  await reviewPrefs.setString(
    'guru_chat',
    jsonEncode([
      {'role': 'user', 'text': 'How much protein do I still need today?'},
      {
        'role': 'model',
        'text':
            'You’re at 0g of your 115g target — 115g left within your '
            'remaining 2,045 kcal. A 180g paneer bhurji (~42g protein) or a '
            'scoop of whey with Greek yogurt will help close the gap cleanly.',
      },
    ]),
  );
  await HabitStore.instance.load();
  final today = DateTime.now();
  final completed = [
    for (var offset = 0; offset < 9; offset++)
      dateKey(today.subtract(Duration(days: offset))),
  ];
  HabitStore.instance.habits
    ..clear()
    ..addAll([
      Habit(
        id: 'review-water',
        name: 'Morning hydration',
        emoji: '💧',
        colorValue: 0xFF7BD0FF,
        completedDates: completed,
      ),
      Habit(
        id: 'review-protein',
        name: 'Hit 140g protein',
        emoji: '🥚',
        colorValue: 0xFFFB7185,
        completedDates: completed,
      ),
      Habit(
        id: 'review-meals',
        name: 'Log all 3 meals',
        emoji: '🍽️',
        colorValue: 0xFFFF6B2B,
        completedDates: completed,
      ),
      Habit(
        id: 'review-sugar',
        name: 'No added sugar after 8pm',
        emoji: '🌙',
        colorValue: 0xFFFBBF24,
      ),
    ]);
  HabitStore.instance.notifyListeners();
  for (var glass = 0; glass < 6; glass++) {
    HabitStore.instance.addWater();
  }
}

class _ReviewApp extends StatelessWidget {
  const _ReviewApp();

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Stitch native review',
    debugShowCheckedModeBanner: false,
    theme: MacroSnapTheme.dark,
    darkTheme: MacroSnapTheme.dark,
    themeMode: ThemeMode.dark,
    home: const _ReviewHub(),
  );
}

class _ReviewHub extends StatefulWidget {
  const _ReviewHub();

  @override
  State<_ReviewHub> createState() => _ReviewHubState();
}

class _ReviewHubState extends State<_ReviewHub> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_seedReviewData());
    });
  }

  @override
  Widget build(BuildContext context) {
    final screens = <(String, WidgetBuilder)>[
      ('Home', (_) => const HomeScreen()),
      ('Habits', (_) => const HabitsTab()),
      ('Create Habit', (_) => const HabitEditorScreen()),
      ('Admin', (_) => const AdminDashboardScreen()),
      ('Settings', (_) => const SettingsScreen()),
      ('Profile', (_) => const ProfileScreen()),
      ('MacroSnap Pro', (_) => const SubscriptionScreen()),
      ('Analysis', (_) => const ActivityAnalysisScreen()),
      ('BMI', (_) => const BmiScreen()),
      ('Diet Plan', (_) => const DietPlanScreen()),
      (
        'Meal Result',
        (_) => const ResultScreen(
          imagePath: '/nonexistent-review-photo.jpg',
          reviewResult: NutritionResult(
            grams: 280,
            confidence: 0.95,
            description: 'High-protein balanced meal',
            dishes: [
              DishItem(
                name: 'Chicken rice bowl',
                caloriesPer100g: 218,
                proteinPer100g: 15.7,
                carbsPer100g: 24.3,
                fatsPer100g: 6.4,
                grams: 280,
                ingredients: [
                  DishIngredient(name: 'Grilled chicken breast', grams: 130),
                  DishIngredient(name: 'Steamed basmati rice', grams: 100),
                  DishIngredient(
                    name: 'Avocado & roasted sweet potato',
                    grams: 50,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      ('Guru chat', (_) => const ChatScreen()),
      ('Scan meal', (_) => const ScanScreen()),
      ('Scan barcode', (_) => const BarcodeScanScreen()),
      (
        'Barcode matched',
        (_) => const BarcodeScanScreen(
          reviewFood: BarcodeFood(
            barcode: '8901262150118',
            name: 'High Protein Buttermilk',
            brand: 'Amul',
            caloriesPer100g: 44,
            proteinPer100g: 7.5,
            carbsPer100g: 2.6,
            fatsPer100g: 0.4,
          ),
          reviewGrams: 200,
        ),
      ),
      ('Manual barcode', (_) => const ManualBarcodeEntryScreen(barcode: '')),
      ('Scan history', (_) => const ScanHistoryScreen()),
      ('Recent foods', (_) => const RecentFoodsScreen()),
      ('Health', (_) => const HealthDashboardScreen()),
      (
        'Step goal picker',
        (_) => const HealthDashboardScreen(reviewOpenGoal: true),
      ),
      ('Leaderboard', (_) => const LeaderboardScreen()),
      ('Friends League', (_) => const FriendsLeagueScreen()),
      ('Invite friends', (_) => const ReferralScreen()),
      ("What's new", (_) => const UpdatesScreen()),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Stitch native review')),
      body: ListView.builder(
        itemCount: screens.length,
        itemBuilder: (context, index) => ListTile(
          title: Text(screens[index].$1),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: screens[index].$2),
          ),
        ),
      ),
    );
  }
}
