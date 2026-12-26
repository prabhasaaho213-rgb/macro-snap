import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/models/diet_profile.dart';
import 'package:macro_snap/screens/diet_plan_screen.dart';
import 'package:macro_snap/services/account_partition.dart';
import 'package:macro_snap/services/onboarding_recovery_store.dart';
import 'package:macro_snap/services/subscription_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('cached diet targets render while cloud and admin checks wait', (
    tester,
  ) async {
    const account = 'diet-test@example.com';
    final profile = <String, dynamic>{
      'weightKg': 70,
      'heightCm': 175,
      'age': 30,
      'gender': 'male',
      'goal': 'maintain',
      'activity': 'sedentary',
      'diet': 'vegetarian',
      'avatar': '😎',
    };
    SharedPreferences.setMockInitialValues({
      AccountPartition.accountIdentifierPreferenceKey: account,
      AccountPartition.key('diet_profile', AccountPartition.suffix(account)):
          jsonEncode(profile),
    });
    final cloud = Completer<({bool available, Map<String, dynamic>? data})>();
    final admin = Completer<bool>();
    DietPlanService.testFetchCloudProfile = ({required account}) => cloud.future;
    SubscriptionService.adminCheckOverride = () => admin.future;
    OnboardingRecoveryStore.testRead = (_) async => null;
    addTearDown(() {
      DietPlanService.testFetchCloudProfile = null;
      SubscriptionService.adminCheckOverride = null;
      OnboardingRecoveryStore.testRead = null;
    });

    await DietPlanService.instance.load(restoreCloud: false);
    await tester.pumpWidget(const MaterialApp(home: DietPlanScreen()));
    await tester.pump();
    expect(find.text('Diet plan'), findsOneWidget);
    expect(find.textContaining('kcal'), findsWidgets);

    cloud.complete((available: true, data: profile));
    admin.complete(false);
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
