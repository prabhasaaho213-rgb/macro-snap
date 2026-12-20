import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/services/legacy_google_link.dart';

void main() {
  test('links only the matching Google account to a password-only user', () {
    LegacyGoogleLinkAction decide(List<String> providers, String? email) =>
        legacyGoogleLinkAction(
          providers: providers,
          currentEmail: email,
          selectedGoogleEmail: 'user@example.com',
        );
    expect(decide(['password'], ' User@example.com '), LegacyGoogleLinkAction.link);
    expect(decide(['password'], 'other@example.com'),
        LegacyGoogleLinkAction.differentAccount);
    expect(decide(['password'], null), LegacyGoogleLinkAction.differentAccount);
    expect(decide(['password', 'google.com'], 'other@example.com'),
        LegacyGoogleLinkAction.signIn);
    expect(decide(['google.com'], 'user@example.com'), LegacyGoogleLinkAction.signIn);
    expect(decide([], null), LegacyGoogleLinkAction.signIn);
  });
}
