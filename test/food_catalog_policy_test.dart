import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:macro_snap/services/auth_http.dart';
import 'package:macro_snap/services/food_catalog.dart';

void main() {
  tearDown(() {
    AuthHttp.tokenOverride = null;
    AuthHttp.client = http.Client();
  });

  test(
    'barcode rate limits are distinguishable from a missing product',
    () async {
      AuthHttp.tokenOverride = ({required forceRefresh}) async => 'test';
      AuthHttp.client = MockClient((_) async => http.Response('{}', 429));
      await expectLater(
        FoodCatalog.lookup('12345678'),
        throwsA(
          isA<BarcodeCatalogException>().having(
            (e) => e.statusCode,
            'statusCode',
            429,
          ),
        ),
      );
    },
  );
}
