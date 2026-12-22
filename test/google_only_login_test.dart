import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:macro_snap/screens/phone_login_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('login offers Google as the only sign-in method', (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(home: PhoneLoginScreen()));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();

    expect(find.text('Log in with Google'), findsOneWidget);
    expect(find.text('Recover an older account'), findsNothing);
    expect(find.text('Use another account'), findsNothing);
    expect(find.byType(TextField), findsNothing);
  });
}
