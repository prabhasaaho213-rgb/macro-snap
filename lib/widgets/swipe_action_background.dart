import 'package:flutter/material.dart';
import '../ui/stitch/stitch_tokens.dart';

/// The coloured background revealed while a habit tile is swiped:
/// green check for complete, red undo for the other direction.
class SwipeActionBackground extends StatelessWidget {
  const SwipeActionBackground({
    super.key,
    required this.rightSwipe,
    this.leftLabel,
  });

  /// True for the complete gesture, false for undo.
  final bool rightSwipe;
  final String? leftLabel;

  @override
  Widget build(BuildContext context) {
    final color = rightSwipe
        ? StitchTokens.success
        : StitchTokens.errorContainer;
    final foreground = rightSwipe
        ? StitchTokens.surfaceContainerLowest
        : StitchTokens.onErrorContainer;
    final label = rightSwipe ? 'Complete' : (leftLabel ?? 'Skip');
    final icon = rightSwipe
        ? Icons.check_circle_rounded
        : label == 'Undo'
        ? Icons.undo_rounded
        : Icons.do_not_disturb_on_rounded;
    return Container(
      decoration: BoxDecoration(
        color: color,
        // Full-bleed square: the outer ClipRRect(28) owns the tile's rounding.
        // A square reveal sits flush under the moving card's rounded corners
        // at every drag position, so the card's corner cutout always shows
        // reveal color — never a dark gap or the page background.
      ),
      alignment: rightSwipe ? Alignment.centerRight : Alignment.centerLeft,
      padding: EdgeInsets.symmetric(horizontal: 28, vertical: 0),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: rightSwipe
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        children: [
          if (!rightSwipe) ...[
            Icon(icon, color: foreground, size: 28),
            const SizedBox(width: 10),
            Text(
              label,
              style: TextStyle(
                color: foreground,
                fontWeight: FontWeight.w900,
                fontSize: 17,
              ),
            ),
          ] else ...[
            Text(
              label,
              style: TextStyle(
                color: foreground,
                fontWeight: FontWeight.w900,
                fontSize: 17,
              ),
            ),
            const SizedBox(width: 10),
            Icon(icon, color: foreground, size: 28),
          ],
        ],
      ),
    );
  }
}
