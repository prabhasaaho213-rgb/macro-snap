import 'package:macro_snap/services/privacy_choices.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/screens/result_screen.dart';
import 'package:macro_snap/data/scan_analysis_repository.dart';
import 'package:macro_snap/services/gemini_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeScanRepository implements ScanAnalysisRepository {
  _FakeScanRepository(this.onAnalyze);

  Future<NutritionResult> Function(String, Map<String, dynamic>?) onAnalyze;

  @override
  bool get isAvailable => true;

  @override
  Future<NutritionResult> analyze(
    String imagePath, {
    Map<String, dynamic>? itemNameCorrection,
  }) => onAnalyze(imagePath, itemNameCorrection);
}

class _FakeScanAllowance implements ScanAllowance {
  @override
  final ValueNotifier<int?> remaining = ValueNotifier<int?>(10);
  int increments = 0;
  @override
  Future<int> incrementScan() async => ++increments;
  @override
  Future<bool> canScan() async => true;
  @override
  Future<bool> refreshFromServer({bool force = false}) async => true;
  @override
  Future<int> getScansRemaining() async => 10 - increments;
  @override
  Future<void> recordServerCounts({
    required int used,
    int? limit,
    DateTime? resetAt,
  }) async {}
  @override
  Future<void> markLimitReached({int? used, DateTime? resetAt}) async {}
}

void main() {
  setUp(() => PrivacyChoices.consentOverride = true);
  tearDown(() => PrivacyChoices.consentOverride = null);
  testWidgets('recheck updates the item and preserves results on failure', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    const initial = NutritionResult(
      dishes: [
        DishItem(
          name: 'Tofu',
          caloriesPer100g: 80,
          proteinPer100g: 8,
          carbsPer100g: 2,
          fatsPer100g: 4,
        ),
      ],
      confidence: 0.9,
    );
    final response = Completer<NutritionResult>();
    Map<String, dynamic>? sent;
    final repository = _FakeScanRepository((_, correction) {
      sent = correction;
      return response.future;
    });
    final allowance = _FakeScanAllowance();
    addTearDown(allowance.remaining.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: ResultScreen(
          imagePath: '',
          reviewResult: initial,
          scanRepository: repository,
          scanAllowance: allowance,
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 3));
    final edit = find.byTooltip('Edit Tofu and recheck photo');
    await tester.ensureVisible(edit);
    await tester.tap(edit);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Paneer');
    await tester.tap(find.text('Recheck photo'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(sent?['name'], 'Paneer');
    expect(sent?['dishes'], ['Tofu']);
    expect(find.text('Rechecking your photo…'), findsOneWidget);
    response.complete(
      const NutritionResult(
        dishes: [
          DishItem(
            name: 'Paneer',
            caloriesPer100g: 265,
            proteinPer100g: 18,
            carbsPer100g: 3,
            fatsPer100g: 20,
          ),
        ],
        confidence: 0.9,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(find.text('Paneer'), findsWidgets);
    expect(allowance.increments, 1);
    expect(find.text('Tofu'), findsNothing);

    repository.onAnalyze = (_, _) async => throw Exception('offline');
    final nextEdit = find.byTooltip('Edit Paneer and recheck photo');
    await tester.ensureVisible(nextEdit);
    await tester.tap(nextEdit);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Cheese');
    await tester.tap(find.text('Recheck photo'));
    await tester.pumpAndSettle();
    expect(find.text('Paneer'), findsWidgets);
    expect(
      find.textContaining('Your previous result is still here'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
