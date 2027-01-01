import 'package:flutter/material.dart';

import '../ui/stitch/stitch_tokens.dart';
import '../ui/stitch/stitch_typography.dart';

/// Global name notifier — Settings writes to it, Home reads from it.
/// Eliminates the race between SharedPreferences reads and routeObserver
/// didPopNext callbacks.
final ValueNotifier<String> userNameNotifier = ValueNotifier('');

/// The app's ONE page transition: a horizontal push with parallax, in both
/// directions — forward and back are the same motion reversed.
///
/// The entering page slides in from the right edge while the page it covers
/// drifts left, which is the push every native app has (iOS, Instagram,
/// Linear). Both pages are fully opaque for the whole run, so they never blend
/// into each other — a fade on a route is what used to read as a rendering
/// glitch rather than a transition.
///
/// This is installed in the [PageTransitionsTheme] (see
/// [MacroSnapTheme._opaquePageTransitions]), so it covers every push in the
/// app: `MaterialPageRoute` and the `habitFlowRoute` helper both use it, and
/// both animate and go back identically.
class OpaqueSlidePageTransitionsBuilder extends PageTransitionsBuilder {
  const OpaqueSlidePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return _SlidePageMotion(
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      child: child,
    );
  }
}

/// Owns the curved animations for the lifetime of the route transition.
/// Route builders can be called repeatedly during a push or pop.
class _SlidePageMotion extends StatefulWidget {
  const _SlidePageMotion({
    required this.animation,
    required this.secondaryAnimation,
    required this.child,
  });

  final Animation<double> animation;
  final Animation<double> secondaryAnimation;
  final Widget child;

  @override
  State<_SlidePageMotion> createState() => _SlidePageMotionState();
}

class _SlidePageMotionState extends State<_SlidePageMotion> {
  late CurvedAnimation _primary;
  late CurvedAnimation _secondary;
  late Animation<Offset> _enter;
  late Animation<Offset> _exit;

  void _connect() {
    _primary = CurvedAnimation(
      parent: widget.animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _secondary = CurvedAnimation(
      parent: widget.secondaryAnimation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _enter = Tween<Offset>(
      begin: const Offset(1, 0),
      end: Offset.zero,
    ).animate(_primary);
    _exit = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(-0.25, 0),
    ).animate(_secondary);
  }

  void _disconnect() {
    _primary.dispose();
    _secondary.dispose();
  }

  @override
  void initState() {
    super.initState();
    _connect();
  }

  @override
  void didUpdateWidget(covariant _SlidePageMotion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation ||
        oldWidget.secondaryAnimation != widget.secondaryAnimation) {
      _disconnect();
      _connect();
    }
  }

  @override
  void dispose() {
    _disconnect();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeOf(context)?.disableAnimations == true) {
      return widget.child;
    }
    return SlideTransition(
      position: _enter,
      child: SlideTransition(position: _exit, child: widget.child),
    );
  }
}

class MacroSnapTheme {
  static Color contrastText(Color foreground, Color background) {
    final ink = foreground.a == 1
        ? foreground
        : Color.alphaBlend(foreground, background);
    final surface = background.computeLuminance();
    final lightness = ink.computeLuminance();
    final ratio = lightness > surface
        ? (lightness + 0.05) / (surface + 0.05)
        : (surface + 0.05) / (lightness + 0.05);
    if (ratio >= 4.5) return foreground;

    final target = surface > 0.179 ? Colors.black : Colors.white;
    var low = 0.0;
    var high = 1.0;
    for (var i = 0; i < 8; i++) {
      final mix = (low + high) / 2;
      final adjusted = Color.lerp(ink, target, mix)!.computeLuminance();
      final contrast = adjusted > surface
          ? (adjusted + 0.05) / (surface + 0.05)
          : (surface + 0.05) / (adjusted + 0.05);
      if (contrast >= 4.55) {
        high = mix;
      } else {
        low = mix;
      }
    }
    return Color.lerp(ink, target, high)!;
  }

  /// Accent ink for ordinary page and card surfaces.
  static Color accentText(
    BuildContext context,
    Color foreground, {
    bool onHero = false,
  }) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Card decorations have a lighter highlight along their top edge. Use
    // that brightest surface when choosing accessible accent text.
    final background = dark
        ? Color.alphaBlend(const Color(0x14FFFFFF), StitchTokens.cardSurface)
        : surfaceLight;
    return contrastText(foreground, background);
  }

  // Orange accents, violet heroes, and near-black base surfaces.
  static const Color neonGreen = StitchTokens.emberOrange;
  static const Color neonPink = Color(0xFFB0281F);
  static const Color neonPurple = StitchTokens.secondary;
  static const Color neonOrange = StitchTokens.emberOrange;
  static const Color neonCyan = StitchTokens.macroFats;
  static const Color activityCyan = Color(0xFF38BDF8);
  static const Color neonYellow = Color(0xFFF4A340);
  static const Color neonRed = Color(0xFFE8481C);
  static const Color successGreen = StitchTokens.success;
  static const Color darkMutedText = StitchTokens.onSurfaceVariant;

  static const LinearGradient accentGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF6B2B), Color(0xFFFFA45E)],
  );

  // ─── Semantic Macro Color Aliases ──────────────────────────
  /// Calories → coin orange (the brand accent)
  static const Color macroCalories = neonOrange;

  /// Protein → warm rose/red
  static const Color macroProtein = StitchTokens.macroProtein;

  /// Carbs → amber
  static const Color macroCarbs = StitchTokens.macroCarbs;

  /// Fats → violet
  static const Color macroFats = StitchTokens.macroFats;

  /// Fiber → green (kept distinct from the violet/orange brand pair so
  /// nutrient rings stay readable against each other)
  static const Color macroFiber = Color(0xFF3EA55A);

  // ─── General Purpose Semantic Tokens ───────────────────────
  /// Primary text color, slightly muted (body text, descriptions)
  static Color textPrimaryMuted(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? StitchTokens.onSurfaceVariant
      : const Color(0xFF475569);

  /// Secondary text color (subtle, for metadata/descriptions)
  static Color textSecondary(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? StitchTokens.onSurfaceVariant
      : const Color(0xFF4A5669);

  /// Tertiary text color (very subtle, for hints/placeholders)
  static Color textTertiary(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? StitchTokens.outline
      : const Color(0xFF505D71);

  /// Quaternary text color for placeholders and other low-emphasis copy.
  static Color textQuaternary(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? StitchTokens.outline
      : const Color(0xFF505D71);

  static Color heroMutedText(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? darkMutedText
      : textSecondary(context);

  /// Green used for TEXT (not fills/icons). Always GREEN in both themes:
  /// after the orange redesign [neonGreen] became the orange accent, so
  /// following it here made the same text flip orange (dark) ↔ green
  /// (light). Instead keep the hue stable and only adjust the shade —
  /// deep green on light cards, a brighter green on near-black cards.
  static Color greenText(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF3DDC84)
      : const Color(0xFF006536);

  /// Subtle border color
  static Color borderSubtle(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? StitchTokens.outlineVariant
      : cardLightBorder;

  // ─── Background & Surface Colors ───────────────────────────
  static const Color heroDarkHighlight = StitchTokens.cardSurface;
  static const Color surfaceDark = StitchTokens.surface;
  static const Color surfaceLight = Color(0xFFE1E6F0);
  static const Color cardLight = Colors.white;
  static const Color heroLight = Color(0xFFF2F5FC);
  static const Color cardLightBorder = Color(0xFFA8B4C6);
  static const Color cardDark = StitchTokens.cardSurface;
  static const Color cardDarkBorder = StitchTokens.outlineVariant;
  static const Color cardDarkLight = StitchTokens.cardSurface;

  // ─── Card Decorations ──────────────────────────────────────
  /// Hero gradient card with neon border (Pop UPI hero card style).
  ///
  /// Theme-aware: dark mode keeps the signature near-black hero gradient;
  /// light mode uses the matching light gradient (same as [habitlyCard]) so
  /// hero cards like "Calorie goal" and "Make it count" never stay dark when
  /// the app is in light theme.
  static BoxDecoration habitlyHeroCard(
    BuildContext context, {
    BorderRadius? borderRadius = const BorderRadius.all(Radius.circular(24)),
    bool showBorder = true,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (isDark) {
      // POP's signature hero look: a vertical violet "curtain" gradient
      // fading to near-black at the edges, not a diagonal neon blend.
      // MacroSnap Obsidian: hierarchy is tonal surface stepping, never a
      // purple-to-black curtain gradient. The hero is the elevated container.
      return StitchTokens.cardDecoration(
        color: cardDarkLight,
        borderRadius: borderRadius,
        showBorder: showBorder,
      );
    }
    return BoxDecoration(
      color: heroLight,
      borderRadius: borderRadius,
      border: showBorder ? Border.all(color: cardLightBorder) : null,
    );
  }

  /// Standard elevated card (POP style — flat black, subtle border, no glow).
  ///
  /// Shares the exact same rich gradient background as the hero "Make it
  /// count" card in dark mode so every card across the app looks uniform.
  /// Light mode uses a matching light gradient to preserve readability.
  static BoxDecoration habitlyCard(
    BuildContext context, {
    BorderRadius? borderRadius = const BorderRadius.all(Radius.circular(16)),
    bool showBorder = true,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (isDark) {
      // POP keeps the violet gradient reserved for hero banners only —
      // ordinary cards/rows are flat black with a hairline border.
      return StitchTokens.cardDecoration(
        color: cardDark,
        borderRadius: borderRadius,
        showBorder: showBorder,
      );
    }
    return BoxDecoration(
      color: cardLight,
      borderRadius: borderRadius,
      border: showBorder ? Border.all(color: cardLightBorder) : null,
    );
  }

  /// Mission-style emoji icon container — a flat tile tinted with the
  /// caller's accent, so each icon reads as its own colored chip instead of
  /// disappearing into the card behind it.
  ///
  /// Deliberately still FLAT: no gradient and no boxShadow/blur. The old glow
  /// smeared while cards were swiped (hence the RepaintBoundary around this
  /// tile in habits_tab.dart) and glyph shadows painted a ghost reflection
  /// under the emoji. Contrast comes from the accent tint and an accent-tinted
  /// hairline border — never from a shadow.
  static BoxDecoration emojiContainer(Color color) {
    // The tile used to ignore `color` entirely and paint almost the same dark
    // surface as the card, so its accent was difficult to see. Blend the
    // accent over a slightly lifted base instead: the white lift separates
    // the tile from the card, the accent supplies the hue.
    final base = Color.alphaBlend(
      Colors.white.withValues(alpha: 0.06),
      cardDarkLight,
    );
    return BoxDecoration(
      color: Color.alphaBlend(color.withValues(alpha: 0.20), base),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(
        color: Color.alphaBlend(color.withValues(alpha: 0.55), cardDarkBorder),
        width: 1,
      ),
    );
  }

  /// Font families that carry COLOUR emoji, checked after Inter.
  ///
  /// Inter has no emoji glyphs, so every emoji in the app is drawn by a fallback
  /// font — and without naming one, that fallback can land on a monochrome
  /// outline emoji face, which is why habit icons looked washed out and
  /// "transparent" rather than like real emoji. Naming the colour emoji
  /// families first makes the engine prefer them. A family that is not
  /// installed is skipped, so this is safe on every platform: "Noto Color
  /// Emoji" on Android, "Apple Color Emoji" on iOS, "Segoe UI Emoji" on
  /// Windows.
  static const List<String> emojiFallback = StitchTypography.emojiFallback;

  /// Style for emoji glyphs — FLAT, with no text shadows.
  ///
  /// Shadows on emoji glyphs previously painted a dark "ghost reflection"
  /// under the emoji (visible when swiping cards or on tinted chips). Every
  /// emoji surface in the app now renders flat; the accent-tinted tile behind
  /// it ([emojiContainer]) provides the depth instead.
  ///
  /// The colour font fallback is set here as well as on the text theme, because
  /// this style is also used where a caller passes a full style of its own
  /// (the icon picker's preview and chips), which would otherwise drop it.
  static TextStyle emojiStyle({double fontSize = 25}) {
    return TextStyle(fontSize: fontSize, fontFamilyFallback: emojiFallback);
  }

  /// Accent pill — POP uses solid-fill badges (e.g. the orange "New" tag),
  /// not low-alpha tinted outlines.
  /// Pill background for accent-coloured badges (scans remaining, meal
  /// streak, kcal totals, "latest release" chip).
  ///
  /// This used to fill the pill with [color] while every call site painted its
  /// icon and label in that same colour — so with the POP orange accent the
  /// header scans badge, the streak pill and the kcal pill all rendered as
  /// empty orange blobs (orange-on-orange). The pill is now a low-alpha tint
  /// of [color] with a matching hairline, so accent-coloured content stays
  /// legible on top in both light and dark themes.
  static BoxDecoration neonPill(Color color) {
    return BoxDecoration(
      color: color.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: color.withValues(alpha: 0.35)),
    );
  }

  // ─── Input Theme ───────────────────────────────────────────
  static InputDecorationTheme _inputTheme(bool dark) {
    final bg = dark ? cardDark : Colors.white;
    final border = dark ? cardDarkBorder : cardLightBorder;
    return InputDecorationTheme(
      filled: true,
      fillColor: bg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(
          color: dark ? neonGreen : const Color(0xFF465368),
          width: 2,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: neonPink, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: neonPink, width: 2),
      ),
      labelStyle: StitchTypography.bodyMd.copyWith(
        color: dark ? StitchTokens.onSurfaceVariant : const Color(0xFF505D71),
      ),
      hintStyle: StitchTypography.bodyMd.copyWith(
        color: dark ? StitchTokens.onSurfaceVariant : const Color(0xFF505D71),
      ),
    );
  }

  static TextTheme _textTheme(Color foreground, Color secondary) =>
      TextTheme(
            displayLarge: StitchTypography.displayLg,
            displayMedium: StitchTypography.displayLgMobile,
            displaySmall: StitchTypography.displayLgMobile,
            headlineLarge: StitchTypography.headlineLg,
            headlineMedium: StitchTypography.headlineMd,
            headlineSmall: StitchTypography.headlineMd,
            titleLarge: StitchTypography.titleLg,
            titleMedium: StitchTypography.titleMd,
            titleSmall: StitchTypography.titleMd,
            bodyLarge: StitchTypography.bodyMd,
            bodyMedium: StitchTypography.bodyMd,
            bodySmall: StitchTypography.labelSm,
            labelLarge: StitchTypography.labelLg,
            labelMedium: StitchTypography.labelSm,
            labelSmall: StitchTypography.labelSm,
          )
          .apply(bodyColor: foreground, displayColor: foreground)
          .copyWith(
            bodySmall: StitchTypography.labelSm.copyWith(color: secondary),
          );

  static ButtonStyle get _primaryButton => FilledButton.styleFrom(
    backgroundColor: StitchTokens.emberOrange,
    foregroundColor: StitchTokens.onPrimaryContainer,
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
    elevation: 0,
    shape: const StadiumBorder(),
    textStyle: StitchTypography.labelLg,
  );

  static const _cardShape = RoundedRectangleBorder(
    borderRadius: StitchTokens.borderLg,
  );
  static const _darkCardShape = RoundedRectangleBorder(
    borderRadius: StitchTokens.borderLg,
    side: BorderSide(color: StitchTokens.outlineVariant, width: 1),
  );
  static const _dialogShape = RoundedRectangleBorder(
    borderRadius: StitchTokens.borderXl,
  );
  static const _sheetShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(
      top: Radius.circular(StitchTokens.radiusXl),
    ),
  );

  static ThemeData get light {
    const foreground = Color(0xFF181D26);
    const secondary = Color(0xFF465368);
    return ThemeData(
      useMaterial3: true,
      colorScheme: const ColorScheme.light(
        primary: Color(0xFF303036),
        secondary: Color(0xFF882641),
        tertiary: Color(0xFF235E66),
        surface: cardLight,
        surfaceContainer: heroLight,
        surfaceTint: Colors.transparent,
        onSurface: foreground,
        onSurfaceVariant: secondary,
        error: Color(0xFF942D45),
      ),
      scaffoldBackgroundColor: surfaceLight,
      pageTransitionsTheme: _opaquePageTransitions,
      inputDecorationTheme: _inputTheme(false),
      filledButtonTheme: FilledButtonThemeData(style: _primaryButton),
      elevatedButtonTheme: ElevatedButtonThemeData(style: _primaryButton),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: const Color(0xFF303036),
          textStyle: StitchTypography.labelLg,
        ),
      ),
      textTheme: _textTheme(foreground, secondary),
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        backgroundColor: surfaceLight,
        foregroundColor: foreground,
        titleTextStyle: StitchTypography.headlineMd.copyWith(color: foreground),
      ),
      cardTheme: const CardThemeData(
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        color: cardLight,
        shape: _cardShape,
      ),
      dialogTheme: const DialogThemeData(
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        backgroundColor: cardLight,
        shape: _dialogShape,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        elevation: 0,
        modalElevation: 0,
        surfaceTintColor: Colors.transparent,
        backgroundColor: cardLight,
        modalBackgroundColor: cardLight,
        shape: _sheetShape,
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        elevation: 0,
        selectedItemColor: foreground,
        unselectedItemColor: Color(0xFF505D71),
        type: BottomNavigationBarType.fixed,
        backgroundColor: cardLight,
      ),
    );
  }

  static ThemeData get dark {
    return ThemeData(
      useMaterial3: true,
      colorScheme: const ColorScheme.dark(
        primary: StitchTokens.emberOrange,
        onPrimary: StitchTokens.onPrimary,
        primaryContainer: StitchTokens.primaryContainer,
        onPrimaryContainer: StitchTokens.onPrimaryContainer,
        secondary: StitchTokens.secondary,
        onSecondary: StitchTokens.onSecondary,
        secondaryContainer: StitchTokens.secondaryContainer,
        onSecondaryContainer: StitchTokens.onSecondaryContainer,
        tertiary: StitchTokens.tertiary,
        onTertiary: StitchTokens.onTertiary,
        error: StitchTokens.error,
        onError: StitchTokens.onError,
        errorContainer: StitchTokens.errorContainer,
        onErrorContainer: StitchTokens.onErrorContainer,
        surface: StitchTokens.surface,
        surfaceTint: Colors.transparent,
        surfaceContainerLowest: StitchTokens.surfaceContainerLowest,
        surfaceContainerLow: StitchTokens.surfaceContainerLow,
        surfaceContainer: StitchTokens.surfaceContainer,
        surfaceContainerHigh: StitchTokens.surfaceContainerHigh,
        surfaceContainerHighest: StitchTokens.surfaceContainerHighest,
        onSurface: StitchTokens.onSurface,
        onSurfaceVariant: StitchTokens.onSurfaceVariant,
        outline: StitchTokens.outline,
        outlineVariant: StitchTokens.outlineVariant,
      ),
      scaffoldBackgroundColor: StitchTokens.background,
      pageTransitionsTheme: _opaquePageTransitions,
      inputDecorationTheme: _inputTheme(true),
      filledButtonTheme: FilledButtonThemeData(style: _primaryButton),
      elevatedButtonTheme: ElevatedButtonThemeData(style: _primaryButton),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: StitchTokens.primary,
          textStyle: StitchTypography.labelLg,
        ),
      ),
      textTheme: _textTheme(
        StitchTokens.onSurface,
        StitchTokens.onSurfaceVariant,
      ),
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        backgroundColor: StitchTokens.surface,
        foregroundColor: StitchTokens.onSurface,
        titleTextStyle: StitchTypography.headlineMd.copyWith(
          color: StitchTokens.onSurface,
        ),
      ),
      dialogTheme: const DialogThemeData(
        elevation: 0,
        backgroundColor: StitchTokens.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        shape: StitchTokens.dialogShape,
      ),
      popupMenuTheme: const PopupMenuThemeData(
        color: StitchTokens.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: StitchTokens.dialogShape,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        elevation: 0,
        modalElevation: 0,
        backgroundColor: StitchTokens.surfaceContainer,
        modalBackgroundColor: StitchTokens.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: StitchTokens.outline,
        shape: StitchTokens.sheetShape,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: StitchTokens.surfaceContainerHighest,
        contentTextStyle: StitchTypography.bodyMd.copyWith(
          color: StitchTokens.onSurface,
        ),
        actionTextColor: StitchTokens.primary,
        shape: const RoundedRectangleBorder(
          borderRadius: StitchTokens.borderMd,
        ),
      ),
      cardTheme: const CardThemeData(
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        color: StitchTokens.cardSurface,
        shape: _darkCardShape,
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        elevation: 0,
        selectedItemColor: StitchTokens.onSurface,
        unselectedItemColor: StitchTokens.onSurfaceVariant,
        type: BottomNavigationBarType.fixed,
        backgroundColor: StitchTokens.surfaceContainerLowest,
      ),
    );
  }

  /// Page transitions with no cross-fade, on every platform.
  ///
  /// Android's Material 3 default is [ZoomPageTransitionsBuilder], which fades
  /// the entering page in from `opacity: 0` while the page below stays drawn
  /// behind it. For the length of the push both screens are painted at once,
  /// which is the "two interfaces blended together" flash seen when opening
  /// Profile from Settings, and on every other pushed page.
  ///
  /// [OpaqueSlidePageTransitionsBuilder] only slides: the new page is fully
  /// opaque from its first frame and covers the old one, so a push reads as a
  /// push instead of a dissolve. It is the single transition for the whole app
  /// — every `MaterialPageRoute` and every `habitFlowRoute` push, in both
  /// directions.
  static const PageTransitionsTheme _opaquePageTransitions =
      PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: OpaqueSlidePageTransitionsBuilder(),
          TargetPlatform.iOS: OpaqueSlidePageTransitionsBuilder(),
          TargetPlatform.fuchsia: OpaqueSlidePageTransitionsBuilder(),
          TargetPlatform.linux: OpaqueSlidePageTransitionsBuilder(),
          TargetPlatform.macOS: OpaqueSlidePageTransitionsBuilder(),
          TargetPlatform.windows: OpaqueSlidePageTransitionsBuilder(),
        },
      );

  // ─── Glass Decoration (unified) ────────────────────────────
  static BoxDecoration glassDecoration(BuildContext context) => habitlyCard(
    context,
    borderRadius: const BorderRadius.all(Radius.circular(24)),
  );
}
