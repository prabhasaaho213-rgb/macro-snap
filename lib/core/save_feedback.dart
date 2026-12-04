import 'package:flutter/material.dart';

import 'app_nav.dart';
import '../ui/stitch/stitch_tokens.dart';

/// One confirmation for every "save" in the app.
///
/// Saves used to confirm themselves in some places and stay silent in others —
/// the diet plan's "Calculate & Save" wrote the profile and said nothing, so
/// the only way to know it worked was to go and look. Routing every save
/// through this keeps the message, the icon and the placement identical.
void showSaved(BuildContext context, {String message = 'Saved'}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  _showSavedOn(messenger, message);
}

/// Confirmation for a save that navigates away in the same action (a logged
/// meal returns to Home), where the calling context is no longer usable.
void showSavedOnApp({String message = 'Saved'}) {
  final messenger = appMessengerKey.currentState;
  if (messenger == null) return;
  _showSavedOn(messenger, message);
}

void _showSavedOn(ScaffoldMessengerState messenger, String message) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(
              Icons.check_circle_rounded,
              color: StitchTokens.success,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
}

/// The counterpart to [showSaved] for a write that did not land.
///
/// Reporting a failure as "Saved" is worse than reporting nothing: the user
/// stops looking and the data is gone.
void showSaveFailed(
  BuildContext context, {
  String message = 'Could not save. Please try again.',
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(
              Icons.error_outline_rounded,
              color: StitchTokens.error,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
}
