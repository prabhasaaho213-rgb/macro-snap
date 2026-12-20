/// Decisions for linking a Google credential to an already signed-in account.
enum LegacyGoogleLinkAction { signIn, link, differentAccount }

LegacyGoogleLinkAction legacyGoogleLinkAction({
  required Iterable<String> providers,
  required String? currentEmail,
  required String selectedGoogleEmail,
}) {
  final ids = providers.toSet();
  if (!ids.contains('password') || ids.contains('google.com')) {
    return LegacyGoogleLinkAction.signIn;
  }
  final current = currentEmail?.trim().toLowerCase();
  final selected = selectedGoogleEmail.trim().toLowerCase();
  if (current == null || current.isEmpty || current != selected) {
    return LegacyGoogleLinkAction.differentAccount;
  }
  return LegacyGoogleLinkAction.link;
}
