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
  _FakeScanAllowance({this.failWrites = false});
  final bool failWrites;
  @override
  final ValueNotifier<int?> remaining = ValueNotifier<int?>(10);
  int increments = 0;
  @override
  Future<int> incrementScan() async {
    final count = ++increments;
    if (failWrites) throw StateError('local storage unavailable');
    return count;
  }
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
  testWidgets('initial scan survives local counter storage failure', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final allowance = _FakeScanAllowance(failWrites: true);
    addTearDown(allowance.remaining.dispose);
    final repository = _FakeScanRepository((_, _) async => const NutritionResult(
      dishes: [DishItem(name: 'Rice', caloriesPer100g: 130,
        proteinPer100g: 2, carbsPer100g: 28, fatsPer100g: 0)],
      confidence: 0.9,
    ));
    await tester.pumpWidget(MaterialApp(home: ResultScreen(
      imagePath: '', scanRepository: repository, scanAllowance: allowance,
    )));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(seconds: 5));
    }
    expect(find.text('Rice'), findsWidgets);
    expect(allowance.increments, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('changing one drink preserves edits on the other drink', (tester) async {
    SharedPreferences.setMockInitialValues({});
    const drink = DishItem(name: 'Milk drink (tea / coffee / Boost)',
      caloriesPer100g: 50, proteinPer100g: 2, carbsPer100g: 5,
      fatsPer100g: 2, grams: 100);
    final allowance = _FakeScanAllowance();
    addTearDown(allowance.remaining.dispose);
    await tester.pumpWidget(MaterialApp(home: ResultScreen(
      imagePath: '', reviewResult: const NutritionResult(
        dishes: [drink, drink], grams: 200, confidence: 0.9),
      scanRepository: _FakeScanRepository((_, _) async => throw StateError('unused')),
      scanAllowance: allowance,
    )));
    await tester.pump(const Duration(seconds: 3));
    final protein = find.text('Protein').first;
    await tester.ensureVisible(protein);
    await tester.tap(protein);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '36');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final coffee = find.text('Coffee').last;
    await tester.ensureVisible(coffee);
    await tester.tap(coffee);
    await tester.pumpAndSettle();
    await tester.ensureVisible(protein);
    await tester.tap(protein);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, '20.0');
    expect(tester.takeException(), isNull);
  });

  testWidgets('targeted recheck updates the selected name and nutrition only', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    const initial = NutritionResult(
      scanReceipt: 'test-receipt',
      dishes: [
        DishItem(name: 'Rice', caloriesPer100g: 130, proteinPer100g: 2,
          carbsPer100g: 28, fatsPer100g: 0, grams: 100),
        DishItem(name: 'Meat piece', caloriesPer100g: 200, proteinPer100g: 10,
          carbsPer100g: 2, fatsPer100g: 12, grams: 50),
      ],
      confidence: 0.9,
      grams: 150,
    );
    Map<String, dynamic>? sent;
    final repository = _FakeScanRepository((_, correction) async {
      sent = correction;
      return const NutritionResult(
        correctionTargetOnly: true,
        confidence: 0.9,
        dishes: [
          DishItem(name: 'Boost milk drink', caloriesPer100g: 110,
            proteinPer100g: 16, carbsPer100g: 8, fatsPer100g: 1, grams: 50),
        ],
      );
    });
    final allowance = _FakeScanAllowance(failWrites: true);
    addTearDown(allowance.remaining.dispose);
    await tester.pumpWidget(MaterialApp(home: ResultScreen(
      imagePath: '', reviewResult: initial, scanRepository: repository,
      scanAllowance: allowance,
    )));
    await tester.pump(const Duration(seconds: 3));
    final edit = find.byTooltip('Edit Meat piece and recheck photo');
    await tester.ensureVisible(edit);
    await tester.tap(edit);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Boost milk drink');
    await tester.tap(find.text('Recheck photo'));
    await tester.pumpAndSettle();
    expect(sent?['targetOnly'], true);
    expect(sent?['receipt'], 'test-receipt');
    expect(sent?['index'], 1);
    expect(find.text('Boost milk drink'), findsWidgets);
    expect(find.text('Meat piece'), findsNothing);
    expect(find.text('Rice'), findsWidgets);
    expect(find.text('50 g · 55 kcal'), findsWidgets);
    expect(find.text('100 g · 130 kcal'), findsWidgets);
    expect(allowance.increments, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('recheck updates the item and preserves results on failure', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    const initial = NutritionResult(
      scanReceipt: 'test-receipt',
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
    expect(allowance.increments, 0);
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
