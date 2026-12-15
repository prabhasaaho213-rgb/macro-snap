import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'stitch_tokens.dart';

/// The components the export reuses across its 40 screens, in Flutter.
///
/// Each one mirrors the markup that repeats in the mock-ups verbatim —
/// `card-elevated`, `card-interactive`, `badge-numeric`, `button-icon` and the
/// macro meter — so a screen is a layout, not a pile of one-off styling.
class StitchSurface extends StatelessWidget {
  const StitchSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(StitchTokens.gutterLg),
    this.radius = StitchTokens.radiusLg,
    this.color,
    this.onTap,
    this.borderColor,
  });

  /// The card variants the export declares.
  const StitchSurface.hero({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(StitchTokens.gutterXl),
    this.onTap,
  }) : radius = StitchTokens.radiusXl,
       color = StitchTokens.cardSurface,
       borderColor = null;

  const StitchSurface.interactive({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(StitchTokens.gutterLg),
    this.onTap,
  }) : radius = StitchTokens.radiusLg,
       color = StitchTokens.cardSurface,
       borderColor = null;

  const StitchSurface.hairline({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(StitchTokens.gutterLg),
    this.onTap,
  }) : radius = StitchTokens.radiusLg,
       color = StitchTokens.cardSurface,
       borderColor = StitchTokens.outlineVariant;

  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final Color? color;
  final Color? borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final body = Container(
      width: double.infinity,
      padding: padding,
      decoration: StitchTokens.cardDecoration(
        color: color ?? StitchTokens.cardSurface,
        borderRadius: BorderRadius.circular(radius),
        border: borderColor == null || borderColor == Colors.transparent
            ? null
            : Border.all(color: borderColor!, width: 0.5),
      ),
      child: child,
    );
    if (onTap == null) return body;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: body,
      ),
    );
  }
}

/// A card surface that keeps ink effects and selected outlines visible.
class StitchCardMaterial extends StatelessWidget {
  const StitchCardMaterial({
    super.key,
    required this.child,
    this.color = StitchTokens.cardSurface,
    this.shape,
    this.borderRadius = StitchTokens.borderLg,
    this.clipBehavior = Clip.none,
  });

  final Widget child;
  final Color color;
  final RoundedRectangleBorder? shape;
  final BorderRadiusGeometry borderRadius;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    final radius = shape?.borderRadius ?? borderRadius;
    final side = shape?.side ?? BorderSide.none;
    return Material(
      type: MaterialType.transparency,
      shape: RoundedRectangleBorder(borderRadius: radius),
      clipBehavior: clipBehavior,
      child: Ink(
        decoration: StitchTokens.cardDecoration(
          color: color,
          borderRadius: radius,
          border: side == BorderSide.none ? null : Border.fromBorderSide(side),
        ),
        child: child,
      ),
    );
  }
}

/// `badge-numeric` — the scans-remaining pill in the header.
class StitchBadge extends StatelessWidget {
  const StitchBadge({
    super.key,
    required this.value,
    this.icon = Icons.bolt_rounded,
    this.label,
  });

  final String value;
  final IconData icon;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: StitchTokens.gutterMd,
          vertical: StitchTokens.gutterSm,
        ),
        decoration: BoxDecoration(
          color: StitchTokens.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(StitchTokens.radiusFull),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: StitchTokens.emberOrange),
            const SizedBox(width: StitchTokens.gutterXs),
            Text(
              value,
              style: StitchTokens.numberSm.copyWith(
                color: StitchTokens.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// `button-icon` — 40 × 40, surface-container, radius md.
class StitchIconButton extends StatelessWidget {
  const StitchIconButton({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(StitchTokens.radiusMd),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: StitchTokens.surfaceContainer,
            borderRadius: BorderRadius.circular(StitchTokens.radiusMd),
          ),
          child: Icon(icon, size: 20, color: StitchTokens.onSurfaceVariant),
        ),
      ),
    );
  }
}

/// Keeps the title and actions readable when larger fonts need a second row.
class StitchHeaderLayout extends StatelessWidget {
  const StitchHeaderLayout({
    super.key,
    required this.title,
    required this.actions,
  });
  final Widget title;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final buttons = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: StitchTokens.gutterXs,
      children: actions,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth <
            230 * MediaQuery.textScalerOf(context).scale(1)) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              title,
              const SizedBox(height: StitchTokens.gutterSm),
              buttons,
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: title),
            if (actions.isNotEmpty)
              const SizedBox(width: StitchTokens.gutterSm),
            buttons,
          ],
        );
      },
    );
  }
}

/// The page header: a whisper-quiet label over the headline, and actions on
/// the right.
class StitchHeader extends StatelessWidget {
  const StitchHeader({
    super.key,
    required this.label,
    required this.headline,
    this.actions = const [],
    this.leading,
  });

  final String label;
  final String headline;
  final List<Widget> actions;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        StitchTokens.pageMargin,
        StitchTokens.gutterXl,
        StitchTokens.pageMargin,
        StitchTokens.gutterMd,
      ),
      child: StitchHeaderLayout(
        title: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 12)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (label.isNotEmpty)
                    Text(
                      label,
                      style: StitchTokens.labelLg.copyWith(
                        color: StitchTokens.onSurfaceVariant,
                      ),
                    ),
                  const SizedBox(height: StitchTokens.gutterXs),
                  Text(
                    headline,
                    style: StitchTokens.headlineLg.copyWith(
                      color: StitchTokens.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          for (var i = 0; i < actions.length; i++) ...[
            if (i > 0) const SizedBox(width: StitchTokens.gutterSm),
            actions[i],
          ],
        ],
      ),
    );
  }
}

/// A section title with its right-aligned counter — "Today's meals · 3 logged".
class StitchSectionTitle extends StatelessWidget {
  const StitchSectionTitle({super.key, required this.title, this.trailing});

  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: StitchTokens.gutterMd),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              title,
              style: StitchTokens.titleLg.copyWith(
                color: StitchTokens.onSurface,
              ),
            ),
          ),
          if (trailing != null)
            Text(
              trailing!,
              style: StitchTokens.numberSm.copyWith(
                color: StitchTokens.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}

/// The calorie arc: one crisp 7 px circle, no glow, percentage in the middle.
class StitchCalorieArc extends StatelessWidget {
  const StitchCalorieArc({
    super.key,
    required this.value,
    this.size = 80,
    this.strokeWidth = 7,
    this.percentage,
  });

  final double value;
  final double size;
  final double strokeWidth;

  /// Pre-formatted percentage; omitted for the screen-reader-only variant.
  final String? percentage;

  @override
  Widget build(BuildContext context) {
    final percent = (value.clamp(0.0, 1.0) * 100).round();
    return Semantics(
      label: '$percent percent of calorie goal reached',
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: Size.square(size),
              painter: _ArcPainter(
                value: value.clamp(0.0, 1.0),
                strokeWidth: strokeWidth,
              ),
            ),
            if (percentage != null)
              Text(
                percentage!,
                style: StitchTokens.numberSm.copyWith(
                  color: StitchTokens.onSurface,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  const _ArcPainter({required this.value, required this.strokeWidth});

  final double value;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: (size.shortestSide - strokeWidth) / 2,
    );
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = StitchTokens.surfaceContainerHighest;
    canvas.drawArc(rect, 0, math.pi * 2, false, track);
    if (value <= 0) return;
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = StitchTokens.emberOrange;
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * value, false, arc);
  }

  @override
  bool shouldRepaint(_ArcPainter oldDelegate) =>
      oldDelegate.value != value || oldDelegate.strokeWidth != strokeWidth;
}

/// One of the three macro meters under the calorie arc.
class StitchMacroMeter extends StatelessWidget {
  const StitchMacroMeter({
    super.key,
    required this.label,
    required this.value,
    required this.target,
    required this.color,
  });

  final String label;
  final double value;
  final double target;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final progress = target <= 0 ? 0.0 : (value / target).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(StitchTokens.gutterMd),
      decoration: StitchTokens.cardDecoration(
        color: StitchTokens.macroTileSurface,
        borderRadius: StitchTokens.borderMd,
        border: Border.all(color: const Color(0xFF282828)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  label,
                  style: StitchTokens.labelSm.copyWith(
                    color: StitchTokens.onSurfaceVariant,
                  ),
                ),
              ),
              Text(
                '${value.round()}g',
                style: StitchTokens.numberSm.copyWith(
                  color: StitchTokens.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: StitchTokens.gutterXs),
          ClipRRect(
            borderRadius: BorderRadius.circular(StitchTokens.radiusFull),
            child: SizedBox(
              height: 6,
              child: Stack(
                children: [
                  Container(color: StitchTokens.surfaceContainerHighest),
                  FractionallySizedBox(
                    widthFactor: progress,
                    child: Container(color: color),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: StitchTokens.gutterXs),
          Text(
            '/ ${target.round()}g',
            style: StitchTokens.labelSm.copyWith(
              color: StitchTokens.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// A quick-action tile: icon over label, flat surface, radius lg.
class StitchQuickAction extends StatelessWidget {
  const StitchQuickAction({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(StitchTokens.radiusLg),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: StitchTokens.gutterXs,
            vertical: StitchTokens.gutterMd,
          ),
          decoration: StitchTokens.cardDecoration(
            color: StitchTokens.cardSurface,
            borderRadius: BorderRadius.circular(StitchTokens.radiusLg),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20, color: color),
              const SizedBox(height: StitchTokens.gutterXs),
              Text(
                label,
                style: StitchTokens.labelSm.copyWith(
                  color: StitchTokens.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One row of a meal list: icon tile, name and macros, calories on the right.
class StitchMealTile extends StatelessWidget {
  const StitchMealTile({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.trailing,
    this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final String trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return StitchSurface.interactive(
      onTap: onTap,
      padding: const EdgeInsets.all(StitchTokens.gutterLg),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: StitchTokens.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(StitchTokens.radiusMd),
            ),
            child: Icon(icon, size: 20, color: iconColor),
          ),
          const SizedBox(width: StitchTokens.gutterMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: StitchTokens.titleMd.copyWith(
                    color: StitchTokens.onSurface,
                  ),
                ),
                const SizedBox(height: StitchTokens.gutterXs),
                Text(
                  subtitle,
                  style: StitchTokens.numberSm.copyWith(
                    color: StitchTokens.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: StitchTokens.gutterMd),
          Text(
            trailing,
            style: StitchTokens.numberSm.copyWith(color: StitchTokens.primary),
          ),
        ],
      ),
    );
  }
}

/// A small pill used for chip-like states ("PRO", "Normal", "This week").
class StitchChip extends StatelessWidget {
  const StitchChip({
    super.key,
    required this.label,
    this.color = StitchTokens.success,
    this.background,
  });

  final String label;
  final Color color;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: StitchTokens.gutterSm,
        vertical: StitchTokens.gutterXs,
      ),
      decoration: BoxDecoration(
        color: background ?? StitchTokens.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(StitchTokens.radiusFull),
      ),
      child: Text(label, style: StitchTokens.labelSm.copyWith(color: color)),
    );
  }
}

/// The floating Guru button the export anchors above the bottom navigation.
class StitchGuruButton extends StatelessWidget {
  const StitchGuruButton({super.key, required this.onTap, this.locked = false});

  final VoidCallback onTap;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: locked
          ? 'Open Guru nutrition chat — Pro'
          : 'Open Guru nutrition chat',
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 48,
          height: 48,
          decoration: const BoxDecoration(
            color: StitchTokens.primaryContainer,
            shape: BoxShape.circle,
          ),
          child: Icon(
            locked ? Icons.lock_outline_rounded : Icons.smart_toy_rounded,
            size: 22,
            color: StitchTokens.onPrimaryContainer,
          ),
        ),
      ),
    );
  }
}

/// The bottom navigation from the export: four flat destinations, the active
/// one in ember orange, always labelled.
class StitchBottomNavItem extends StatelessWidget {
  const StitchBottomNavItem({
    super.key,
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = isSelected
        ? StitchTokens.emberOrange
        : StitchTokens.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(StitchTokens.radiusMd),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: StitchTokens.gutterXs),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(icon, size: 22, color: color),
              const SizedBox(height: StitchTokens.gutterXs),
              // Keep every destination name visible when Android's large-text
              // setting is enabled. The semantics label above remains the
              // full, unscaled name for TalkBack.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  style: StitchTokens.labelSm.copyWith(color: color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The shell that wraps a bottom navigation, as the export's pages do.
class StitchBottomNav extends StatelessWidget {
  const StitchBottomNav({super.key, required this.items});

  final List<Widget> items;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: StitchTokens.surfaceContainerLowest,
        border: Border(
          top: BorderSide(color: StitchTokens.outlineVariant, width: 0.5),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: StitchTokens.gutterLg,
            vertical: StitchTokens.gutterSm,
          ),
          child: Row(
            children: [
              for (final item in items) Expanded(child: Center(child: item)),
            ],
          ),
        ),
      ),
    );
  }
}
