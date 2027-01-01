import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:macro_snap/models/meal_record.dart';
import 'package:macro_snap/screens/scan_history_screen.dart';
import 'package:macro_snap/services/account_partition.dart';
import 'package:macro_snap/services/scan_history_store.dart';

MealRecord scan(String id, {String name = 'Rice', String? imagePath}) =>
    MealRecord(
      id: id,
      date: DateTime(2026, 12, 5),
      name: name,
      category: 'scan_history',
      calories: 130,
      protein: 3,
      carbs: 28,
      fats: 1,
      fiber: 1,
      serving: '100 g',
      servingGrams: 100,
      imagePath: imagePath,
      items: const [
        MealItem(
          name: 'Rice',
          grams: 100,
          calories: 130,
          protein: 3,
          carbs: 28,
          fats: 1,
        ),
      ],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'unlogged scans persist, corrections replace them, and accounts stay separate',
    () async {
      SharedPreferences.setMockInitialValues({
        AccountPartition.accountIdentifierPreferenceKey: 'first@example.com',
      });
      final prefs = await SharedPreferences.getInstance();
      final first = ScanHistoryStore.captureAccountKey();
      await ScanHistoryStore.save(
        scan('one', imagePath: 'private.jpg'),
        accountKey: first,
      );
      await ScanHistoryStore.save(
        scan('one', name: 'Brown rice'),
        accountKey: first,
      );
      final history = await ScanHistoryStore.load();
      expect(history, hasLength(1));
      expect(history.single.name, 'Brown rice');
      expect(history.single.imagePath, isNull);
      expect(history.single.items.single.grams, 100);

      await prefs.setString(
        AccountPartition.accountIdentifierPreferenceKey,
        'second@example.com',
      );
      expect(await ScanHistoryStore.load(), isEmpty);
      await ScanHistoryStore.save(scan('late'), accountKey: first);
      expect(await ScanHistoryStore.load(), isEmpty);
      await prefs.setString(
        AccountPartition.accountIdentifierPreferenceKey,
        'first@example.com',
      );
      expect(await ScanHistoryStore.load(), hasLength(1));
    },
  );

  test('history merges the first log with its scan without duplication', () {
    final saved = scan('one');
    final logged = scan('one', name: 'Corrected rice');
    final merged = mergeScanHistory([saved], [logged, scan('two')]);
    expect(merged, hasLength(2));
    expect(
      merged.firstWhere((meal) => meal.id == 'one').name,
      'Corrected rice',
    );
    expect(
      isScanHistoryMeal(
        MealRecord(
          id: 'a3db6986-9f46-4b09-9300-71e26d3ef6ea',
          date: DateTime(2026),
          name: 'Rice',
          category: 'recent',
          calories: 130,
          protein: 3,
          carbs: 28,
          fats: 1,
          fiber: 1,
          serving: '100g',
        ),
      ),
      isFalse,
    );
  });
}
