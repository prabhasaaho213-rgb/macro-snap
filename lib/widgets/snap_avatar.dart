import 'localized_text.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/haptics.dart';
import '../core/theme.dart';
import '../ui/stitch/stitch_tokens.dart';
import 'gradient_button.dart';

/// One illustrated profile picture in the app's avatar set.
///
/// The art ships as the supplied 512 px transparent PNGs under
/// `assets/images/avatars/`, one per avatar, rather than being drawn in code:
/// these are full illustrations with faces, hair and lighting, which a
/// CustomPainter could not reproduce faithfully. The files keep the pack's own
/// numbered names, and [SnapAvatarStyle.asset] points at them, so replacing the
/// pack later is a file swap.
class SnapAvatarStyle {
  const SnapAvatarStyle({
    required this.id,
    required this.label,
    this.asset,
    this.icon,
    this.iconColor,
  });

  /// Stable id stored on the profile (`art:panda`). Never rename one: it is
  /// persisted on the device, synced with the diet profile, and written into
  /// the leaderboard and league rows other people read.
  final String id;

  /// Spoken by a screen reader in the picker.
  final String label;

  /// Bundled image for this avatar.
  final String? asset;

  /// Material symbols supplied by the onboarding design.
  final IconData? icon;
  final Color? iconColor;
}

/// The avatar set, in picker order (the order of the approved sheet).
class SnapAvatars {
  const SnapAvatars._();

  /// Prefix that separates an illustrated avatar from a legacy emoji.
  ///
  /// Profiles saved before this existed hold an emoji (`😎`), and the app has
  /// to keep rendering those instead of showing a blank disc.
  static const String prefix = 'art:';

  static const List<SnapAvatarStyle> setup = [
    SnapAvatarStyle(
      id: 'sprinter',
      label: 'Sprinter',
      icon: Icons.face_6,
      iconColor: StitchTokens.emberOrange,
    ),
    SnapAvatarStyle(
      id: 'runner',
      label: 'Runner',
      icon: Icons.face_3,
      iconColor: StitchTokens.secondary,
    ),
    SnapAvatarStyle(
      id: 'lifter',
      label: 'Lifter',
      icon: Icons.face_2,
      iconColor: StitchTokens.success,
    ),
    SnapAvatarStyle(
      id: 'cyclist',
      label: 'Cyclist',
      icon: Icons.face_4,
      iconColor: StitchTokens.macroCarbs,
    ),
    SnapAvatarStyle(
      id: 'yogi',
      label: 'Yogi',
      icon: Icons.face_5,
      iconColor: StitchTokens.macroProtein,
    ),
    SnapAvatarStyle(
      id: 'chef',
      label: 'Chef',
      icon: Icons.face,
      iconColor: StitchTokens.primary,
    ),
    SnapAvatarStyle(
      id: 'zen',
      label: 'Zen',
      icon: Icons.sentiment_satisfied,
      iconColor: StitchTokens.macroFats,
    ),
    SnapAvatarStyle(
      id: 'bolt',
      label: 'Bolt',
      icon: Icons.bolt,
      iconColor: StitchTokens.emberOrange,
    ),
  ];

  static const List<SnapAvatarStyle> all = [
    SnapAvatarStyle(
      id: 'cool-guy',
      label: 'Cool guy',
      asset: 'assets/images/avatars/01_cool_guy.png',
    ),
    SnapAvatarStyle(
      id: 'headphones-girl',
      label: 'Headphones girl',
      asset: 'assets/images/avatars/02_headphones_girl.png',
    ),
    SnapAvatarStyle(
      id: 'pixel-guy',
      label: 'Pixel guy',
      asset: 'assets/images/avatars/03_pixel_guy.png',
    ),
    SnapAvatarStyle(
      id: 'astronaut',
      label: 'Astronaut',
      asset: 'assets/images/avatars/04_astronaut.png',
    ),
    SnapAvatarStyle(
      id: 'cap-guy',
      label: 'Cap guy',
      asset: 'assets/images/avatars/05_cap_guy.png',
    ),
    SnapAvatarStyle(
      id: 'masked-guy',
      label: 'Masked guy',
      asset: 'assets/images/avatars/06_masked_guy.png',
    ),
    SnapAvatarStyle(
      id: 'glasses-girl',
      label: 'Glasses girl',
      asset: 'assets/images/avatars/07_glasses_girl.png',
    ),
    SnapAvatarStyle(
      id: 'bearded-guy',
      label: 'Bearded guy',
      asset: 'assets/images/avatars/08_bearded_guy.png',
    ),
    SnapAvatarStyle(
      id: 'purple-hoodie',
      label: 'Purple hoodie',
      asset: 'assets/images/avatars/09_purple_hoodie.png',
    ),
    SnapAvatarStyle(
      id: 'cap-girl',
      label: 'Cap girl',
      asset: 'assets/images/avatars/10_cap_girl.png',
    ),
    SnapAvatarStyle(
      id: 'panda',
      label: 'Panda',
      asset: 'assets/images/avatars/11_panda.png',
    ),
    SnapAvatarStyle(
      id: 'book-reader',
      label: 'Book reader',
      asset: 'assets/images/avatars/12_book_reader.png',
    ),
    SnapAvatarStyle(
      id: 'music-fan',
      label: 'Music fan',
      asset: 'assets/images/avatars/13_music_fan.png',
    ),
    SnapAvatarStyle(
      id: 'mystery-hood',
      label: 'Mystery hood',
      asset: 'assets/images/avatars/14_mystery_hood.png',
    ),
    SnapAvatarStyle(
      id: 'peace-girl',
      label: 'Peace girl',
      asset: 'assets/images/avatars/15_peace_girl.png',
    ),
    SnapAvatarStyle(
      id: 'sunglasses-guy',
      label: 'Sunglasses guy',
      asset: 'assets/images/avatars/16_sunglasses_guy.png',
    ),
    SnapAvatarStyle(
      id: 'dj',
      label: 'DJ',
      asset: 'assets/images/avatars/17_dj.png',
    ),
    SnapAvatarStyle(
      id: 'mountain-view',
      label: 'Mountain view',
      asset: 'assets/images/avatars/18_mountain_view.png',
    ),
    SnapAvatarStyle(
      id: 'bubblegum-guy',
      label: 'Bubblegum guy',
      asset: 'assets/images/avatars/19_bubblegum_guy.png',
    ),
    SnapAvatarStyle(
      id: 'cool-cat',
      label: 'Cool cat',
      asset: 'assets/images/avatars/20_cool_cat.png',
    ),
  ];

  /// The stored value for an id: `art:panda`.
  static String encode(String id) => '$prefix$id';

  /// The style a stored avatar value refers to, or null for an emoji or a
  /// value written by a newer build than this one.
  static SnapAvatarStyle? byStored(String? stored) {
    if (stored == null || !stored.startsWith(prefix)) return null;
    final id = stored.substring(prefix.length);
    for (final style in all) {
      if (style.id == id) return style;
    }
    for (final style in setup) {
      if (style.id == id) return style;
    }
    return null;
  }
}

/// A profile picture: the chosen illustration when the profile holds one, or
/// the stored emoji / first letter otherwise.
class SnapAvatar extends StatelessWidget {
  const SnapAvatar({
    super.key,
    required this.avatar,
    this.size = 64,
    this.fallbackInitial,
    this.showEditBadge = false,
  });

  /// The value from [DietProfile.avatar] — `art:<id>` or a legacy emoji.
  final String? avatar;

  final double size;

  /// Shown when there is neither an illustrated avatar nor an emoji.
  final String? fallbackInitial;

  /// A small pencil in the corner, for the one place the avatar is editable.
  final bool showEditBadge;

  @override
  Widget build(BuildContext context) {
    final style = SnapAvatars.byStored(avatar);
    final badge = showEditBadge ? _EditBadge(size: size) : null;

    if (style == null) {
      final stored = avatar?.trim() ?? '';
      // An ID from a newer app version must never be drawn as a long string
      // inside the circle. Preserve legacy emoji as a single grapheme.
      final text = stored.isEmpty || stored.startsWith(SnapAvatars.prefix)
          ? _initial(fallbackInitial)
          : stored.characters.first;
      return SizedBox(
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: size,
              height: size,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: MacroSnapTheme.accentGradient,
                shape: BoxShape.circle,
              ),
              child: Padding(
                padding: EdgeInsets.all(size * 0.1),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    text,
                    style: TextStyle(
                      fontSize: size * 0.42,
                      fontWeight: FontWeight.w800,
                      color: Colors.black,
                    ),
                  ),
                ),
              ),
            ),
            ?badge,
          ],
        ),
      );
    }

    if (style.icon != null) {
      return SizedBox(
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Semantics(
              label: '${style.label} avatar',
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  color: StitchTokens.surfaceContainerHigh,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Icon(
                    style.icon,
                    color: style.iconColor,
                    size: size * 0.60,
                  ),
                ),
              ),
            ),
            ?badge,
          ],
        ),
      );
    }

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          ClipOval(
            child: Image.asset(
              style.asset!,
              width: size,
              height: size,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.medium,
              cacheWidth: math.min(
                512,
                math.max(
                  1,
                  (size * (MediaQuery.maybeDevicePixelRatioOf(context) ?? 1))
                      .ceil(),
                ),
              ),
              // A missing asset must not paint Flutter's error glyph into a
              // leaderboard row: fall back to the initial the row would have
              // shown without an avatar.
              errorBuilder: (context, error, stack) => Container(
                width: size,
                height: size,
                alignment: Alignment.center,
                color: MacroSnapTheme.neonOrange,
                child: Text(
                  _initial(fallbackInitial),
                  style: TextStyle(
                    fontSize: size * 0.42,
                    fontWeight: FontWeight.w800,
                    color: Colors.black,
                  ),
                ),
              ),
            ),
          ),
          // A screen reader should hear who the picture is, not "image".
          Semantics(
            label: '${style.label} avatar',
            child: const SizedBox.expand(),
          ),
          ?badge,
        ],
      ),
    );
  }

  static String _initial(String? name) {
    final trimmed = name?.trim() ?? '';
    return trimmed.isEmpty ? 'U' : trimmed.characters.first.toUpperCase();
  }
}

class _EditBadge extends StatelessWidget {
  const _EditBadge({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final badge = size * 0.36;
    return Positioned(
      right: -2,
      bottom: -2,
      child: Container(
        width: badge,
        height: badge,
        decoration: BoxDecoration(
          color: MacroSnapTheme.neonOrange,
          shape: BoxShape.circle,
          border: Border.all(
            color: Theme.of(context).brightness == Brightness.dark
                ? MacroSnapTheme.cardDark
                : Colors.white,
            width: 2.5,
          ),
        ),
        child: Icon(
          Icons.edit_rounded,
          size: badge * 0.52,
          color: Colors.black,
        ),
      ),
    );
  }
}

/// Bottom sheet that lets the user choose an illustrated avatar.
///
/// Returns the stored value (`art:<id>`) or null when dismissed.
Future<String?> showSnapAvatarPicker(BuildContext context, {String? current}) {
  var selectedAvatar = current;
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.transparent,
    shape: const RoundedRectangleBorder(),
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final insets = MediaQuery.viewPaddingOf(ctx);
        final horizontalInset = 20.0 + math.max(insets.left, insets.right);

        return Container(
          decoration: BoxDecoration(
            color: isDark ? StitchTokens.surfaceContainer : Colors.white,
            border: const Border.fromBorderSide(StitchTokens.popupBorder),
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(StitchTokens.radiusXl),
            ),
          ),
          padding: EdgeInsets.fromLTRB(
            horizontalInset,
            12,
            horizontalInset,
            22,
          ),
          child: SafeArea(
            top: false,
            left: false,
            right: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: MacroSnapTheme.textTertiary(ctx),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    const Expanded(
                      child: LocalizedText(AppText.chooseYourAvatar,
                        style: StitchTokens.headlineMd,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                Text(
                  'Shown on leaderboards and friends leagues',
                  style: StitchTokens.bodyMd.copyWith(
                    color: MacroSnapTheme.textSecondary(ctx),
                  ),
                ),
                const SizedBox(height: 18),
                // Twenty tiles is five rows on a phone: scroll rather than
                // relying on the sheet being tall enough on a small screen.
                ConstrainedBox(
                  // Tall enough for five rows of full-width tiles on a typical
                  // phone, short enough that the sheet never swallows the page.
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(ctx).size.height * 0.58,
                  ),
                  child: SingleChildScrollView(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        const columns = 4;
                        const spacing = 12.0;
                        const avatars = SnapAvatars.all;
                        final tileSize = math.min(
                          _AvatarChoice.maxSize,
                          (constraints.maxWidth - spacing * (columns - 1)) /
                              columns,
                        );
                        return SizedBox(
                          width: constraints.maxWidth,
                          child: Column(
                            spacing: spacing,
                            children: [
                              for (
                                var start = 0;
                                start < avatars.length;
                                start += columns
                              )
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  spacing: spacing,
                                  children: [
                                    for (final avatar
                                        in avatars.skip(start).take(columns))
                                      _AvatarChoice(
                                        style: avatar,
                                        size: tileSize,
                                        selected:
                                            selectedAvatar ==
                                            SnapAvatars.encode(avatar.id),
                                        onSelect: () => setSheetState(
                                          () => selectedAvatar =
                                              SnapAvatars.encode(avatar.id),
                                        ),
                                      ),
                                  ],
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: StitchTokens.gutterMd),
                GradientButton(
                  label: 'Save avatar',
                  onPressed: selectedAvatar == null
                      ? null
                      : () => Navigator.pop(ctx, selectedAvatar),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _AvatarChoice extends StatelessWidget {
  const _AvatarChoice({
    required this.style,
    required this.size,
    required this.selected,
    required this.onSelect,
  });

  final SnapAvatarStyle style;

  /// The whole tile, ring included. The caller fits this to the sheet width.
  final double size;
  final bool selected;
  final VoidCallback onSelect;

  /// Largest a tile grows on a wide screen. At 76 four of them plus the
  /// spacing still leave five rows inside the sheet's height cap on a 851 dp
  /// phone, so no face is hidden behind a scroll.
  static const double maxSize = 76;

  /// Keep the picture the same size when the selection ring gets thicker.
  static const double _chrome = 9;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      button: true,
      selected: selected,
      label: style.label,
      child: GestureDetector(
        onTap: () {
          Haptics.tap();
          onSelect();
        },
        child: AnimatedContainer(
          key: ValueKey('avatar-tile-${style.id}'),
          duration: const Duration(milliseconds: 140),
          width: size,
          height: size,
          padding: const EdgeInsets.all(_chrome / 2),
          decoration: BoxDecoration(
            color: selected
                ? StitchTokens.primaryContainer
                : isDark
                ? StitchTokens.surfaceContainerLow
                : Theme.of(context).colorScheme.surfaceContainerLow,
            borderRadius: StitchTokens.borderXl,
            border: selected
                ? Border.all(
                    color: Theme.of(context).colorScheme.onSurface,
                    width: 2,
                  )
                : Border.all(color: StitchTokens.outlineVariant),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SnapAvatar(
                avatar: SnapAvatars.encode(style.id),
                size: (size - _chrome) * 0.86,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
