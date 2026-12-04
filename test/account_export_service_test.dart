import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/services/account_export_service.dart';

void main() {
  test('meal CSV escapes quoted fields, newlines and formula-like text', () {
    final csv = encodeMealExportCsv([
      {
        'name': 'Rice, "dal"',
        'serving': 'bowl\nlarge',
        'calories': 430,
        'category': '=1+1',
      },
    ]);
    expect(csv, contains('"Rice, ""dal"""'));
    expect(csv, contains('"bowl\nlarge"'));
    expect(csv, contains("'=1+1"));
    expect(csv, contains(',430,'));
  });
}
