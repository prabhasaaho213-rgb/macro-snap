import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/core/app_nav.dart';
import 'package:macro_snap/data/scan_analysis_repository.dart';
import 'package:macro_snap/screens/scan_screen.dart';
import 'package:macro_snap/widgets/tab_page_reveal.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _CountingAllowance extends LocalScanAllowance {
  int refreshes = 0;

  @override
  Future<bool> refreshFromServer({bool force = false}) async {
    refreshes++;
    return true;
  }

  @override
  Future<int> getScansRemaining() async => 0;
}

class _StalledAllowance extends _CountingAllowance {
  final pending = Completer<bool>();

  @override
  Future<bool> refreshFromServer({bool force = false}) {
    refreshes++;
    return pending.future;
  }
}

void main() {
  testWidgets('rapid revisits share an in-flight scan refresh', (tester) async {
    SharedPreferences.setMockInitialValues({});
    scanTabVisible.value = true;
    final allowance = _StalledAllowance();
    await tester.pumpWidget(
      MaterialApp(
        home: ScanScreen(waitForTabVisibility: true, allowance: allowance),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(allowance.refreshes, 1);
    scanTabVisible.value = false;
    scanTabVisible.value = true;
    await tester.pump(const Duration(milliseconds: 250));
    expect(allowance.refreshes, 1);
    allowance.pending.complete(true);
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    scanTabVisible.value = false;
  });
  testWidgets(
    'prebuilt Scan stays passive until visible and cancels rapid exits',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      scanTabVisible.value = false;
      final allowance = _CountingAllowance();
      await tester.pumpWidget(
        MaterialApp(
          home: ScanScreen(waitForTabVisibility: true, allowance: allowance),
        ),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(allowance.refreshes, 0);

      scanTabVisible.value = true;
      await tester.pump(const Duration(milliseconds: 100));
      scanTabVisible.value = false;
      await tester.pump(const Duration(seconds: 1));
      expect(allowance.refreshes, 0);

      scanTabVisible.value = true;
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();
      expect(allowance.refreshes, 1);
      await tester.pumpWidget(const SizedBox.shrink());
      scanTabVisible.value = false;
    },
  );

  testWidgets('cold tabs can skip their mount animation', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: TabPageReveal(
          active: true,
          direction: 1,
          animateOnMount: false,
          child: Text('Ready'),
        ),
      ),
    );
    final slide = tester.widget<SlideTransition>(
      find
          .descendant(
            of: find.byType(TabPageReveal),
            matching: find.byType(SlideTransition),
          )
          .first,
    );
    expect(slide.position.value, Offset.zero);
  });
}
