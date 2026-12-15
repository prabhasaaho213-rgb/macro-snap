import 'package:flutter/material.dart';
import '../ui/stitch/stitch_tokens.dart';

class GradientButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Gradient? gradient;
  final VoidCallback? onPressed;
  final double height;
  final double? width;
  final bool loading;
  final bool disabled;

  const GradientButton({
    super.key,
    required this.label,
    this.icon,
    this.gradient,
    this.onPressed,
    this.height = 56,
    this.width,
    this.loading = false,
    this.disabled = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDisabled = disabled || loading || onPressed == null;
    return SizedBox(
      width: width ?? double.infinity,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: isDisabled
              ? StitchTokens.surfaceContainerHighest
              : StitchTokens.primaryContainer,
          gradient: isDisabled ? null : gradient,
          borderRadius: StitchTokens.borderLg,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: StitchTokens.borderLg,
            onTap: isDisabled ? null : onPressed,
            child: Center(
              child: loading
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: StitchTokens.onSurfaceVariant,
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (icon != null) ...[
                          Icon(
                            icon,
                            color: isDisabled
                                ? StitchTokens.onSurfaceVariant
                                : gradient == null
                                ? StitchTokens.onPrimaryContainer
                                : Colors.black,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                        ],
                        // Flexible + FittedBox(scaleDown): a label longer
                        // than the button shrinks to fit instead of being
                        // cut with an ellipsis — the CTA always reads fully.
                        Flexible(
                          child: Tooltip(
                            message: label,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                label,
                                maxLines: 1,
                                softWrap: false,
                                style: TextStyle(
                                  color: isDisabled
                                      ? StitchTokens.onSurfaceVariant
                                      : gradient == null
                                      ? StitchTokens.onPrimaryContainer
                                      : Colors.black,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
