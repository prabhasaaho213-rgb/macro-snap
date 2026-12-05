import 'package:flutter/material.dart';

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
    // Incoming page: enters from the right EDGE and eases to rest, so a pop
    // is the same motion reversed and the page leaves the screen completely.
    //
    // It used to travel only 18% of the width: on a pop the page stopped a
    // fifth of the way across and was then removed, which read as a stutter
    // or a half-finished animation — the broken back gesture reported on
    // Settings and Profile.
    final enter = Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          ),
        );
    // The page underneath: drifts left as it is covered, and slides back as
    // the top page is popped. This is what makes the push feel layered instead
    // of like a sheet swapping in place.
    final exit = Tween<Offset>(begin: Offset.zero, end: const Offset(-0.25, 0))
        .animate(
          CurvedAnimation(
            parent: secondaryAnimation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          ),
        );
    return SlideTransition(
      position: enter,
      child: SlideTransition(position: exit, child: child),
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
    final background = dark
        ? (onHero ? heroDarkHighlight : cardDarkLight)
        : surfaceLight;
    return contrastText(foreground, background);
  }

  // Orange accents, violet heroes, and near-black base surfaces.
  static const Color neonGreen = Color(0xFFFF6B2B);
  static const Color neonPink = Color(0xFFB0281F);
  static const Color neonPurple = Color(0xFF7BD0FF);
  static const Color neonOrange = neonGreen;
  static const Color neonCyan = Color(0xFF38BDF8);
  static const Color activityCyan = Color(0xFF38BDF8);
  static const Color neonYellow = Color(0xFFF4A340);
  static const Color neonRed = Color(0xFFE8481C);
  static const Color successGreen = Color(0xFF34D399);
  static const Color darkMutedText = Color(0xFFA8ABB0);

  static const LinearGradient accentGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF6B2B), Color(0xFFFFA45E)],
  );

  // ─── Semantic Macro Color Aliases ──────────────────────────
  /// Calories → coin orange (the brand accent)
  static const Color macroCalories = neonOrange;

  /// Protein → warm rose/red
  static const Color macroProtein = Color(0xFFFB7185);

  /// Carbs → amber
  static const Color macroCarbs = Color(0xFFFBBF24);

  /// Fats → violet
  static const Color macroFats = Color(0xFF38BDF8);

  /// Fiber → green (kept distinct from the violet/orange brand pair so
  /// nutrient rings stay readable against each other)
  static const Color macroFiber = Color(0xFF3EA55A);

  // ─── General Purpose Semantic Tokens ───────────────────────
  /// Primary text color, slightly muted (body text, descriptions)
  static Color textPrimaryMuted(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? Colors.white70
      : const Color(0xFF475569);

  /// Secondary text color (subtle, for metadata/descriptions)
  static Color textSecondary(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFFA8ABB0)
      : const Color(0xFF4A5669);

  /// Tertiary text color (very subtle, for hints/placeholders)
  static Color textTertiary(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF8E9196)
      : const Color(0xFF505D71);

  /// Quaternary text color for placeholders and other low-emphasis copy.
  static Color textQuaternary(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? contrastText(Colors.white38, cardDarkLight)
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
      ? Colors.white10
      : cardLightBorder;

  // ─── Background & Surface Colors ───────────────────────────
  static const Color heroDarkHighlight = Color(0xFF1E2022);
  static const Color surfaceDark = Color(0xFF121416);
  static const Color surfaceLight = Color(0xFFE1E6F0);
  static const Color cardLight = Colors.white;
  static const Color heroLight = Color(0xFFF2F5FC);
  static const Color cardLightBorder = Color(0xFFA8B4C6);
  static const Color cardDark = Color(0xFF1A1C1E);
  static const Color cardDarkBorder = Color(0xFF2E3136);
  static const Color cardDarkLight = Color(0xFF1E2022);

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
      return BoxDecoration(
        color: cardDarkLight,
        borderRadius: borderRadius,
        border: showBorder
            ? Border.all(color: cardDarkBorder, width: 0.5)
            : null,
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
      return BoxDecoration(
        color: cardDark,
        borderRadius: borderRadius,
        border: showBorder ? Border.all(color: cardDarkBorder) : null,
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
    // The tile used to ignore `color` entirely and paint cardDarkLight
    // (#1C1C1C) on a cardDark (#141414) card — an 8-step RGB difference, so
    // neither the tile nor the habit's own accent was visible. Blend the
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
  static const List<String> emojiFallback = [
    'Noto Color Emoji',
    'Apple Color Emoji',
    'Segoe UI Emoji',
  ];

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
      labelStyle: TextStyle(
        fontSize: 14,
        color: dark
            ? Colors.white.withValues(alpha: 0.64)
            : const Color(0xFF505D71),
      ),
      hintStyle: TextStyle(
        fontSize: 14,
        color: dark ? Colors.white70 : const Color(0xFF505D71),
      ),
    );
  }

  // ─── Light Theme ───────────────────────────────────────────
  static ThemeData get light {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.light(
        primary: const Color(0xFF303036),
        secondary: const Color(0xFF882641),
        tertiary: const Color(0xFF235E66),
        surface: cardLight,
        surfaceContainer: heroLight,
        onSurface: const Color(0xFF181D26),
        onSurfaceVariant: const Color(0xFF465368),
        error: const Color(0xFF942D45),
      ),
      scaffoldBackgroundColor: surfaceLight,
      pageTransitionsTheme: _opaquePageTransitions,
      inputDecorationTheme: _inputTheme(false),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: neonGreen,
          foregroundColor: Colors.black,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          textStyle: const TextStyle(
            fontFamily: 'InstrumentSans',
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: const Color(0xFF303036),
          textStyle: const TextStyle(
            fontFamily: 'InstrumentSans',
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      // Inter is bundled as an asset (assets/fonts/Inter.ttf) — referenced
      // directly so there is no runtime font fetch. The variable font covers
      // every weight the theme uses.
      textTheme: ThemeData.light().textTheme
          .apply(
            fontFamily: 'InstrumentSans',
            fontFamilyFallback: emojiFallback,
          )
          .copyWith(
            displayLarge: const TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w900,
              letterSpacing: -1,
              fontFamily: 'WixMadeforDisplay',
            ),
            displayMedium: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.5,
              fontFamily: 'WixMadeforDisplay',
            ),
            headlineLarge: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              fontFamily: 'WixMadeforDisplay',
            ),
            headlineMedium: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              fontFamily: 'InstrumentSans',
            ),
            titleLarge: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              fontFamily: 'InstrumentSans',
            ),
            titleMedium: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              fontFamily: 'InstrumentSans',
            ),
            bodyLarge: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              fontFamily: 'InstrumentSans',
            ),
            bodyMedium: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              fontFamily: 'InstrumentSans',
            ),
            labelLarge: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              fontFamily: 'InstrumentSans',
            ),
          ),
      appBarTheme: const AppBarTheme(
        elevation: 0,
        centerTitle: true,
        backgroundColor: Colors.transparent,
        foregroundColor: Color(0xFF1A1A1A),
        titleTextStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: Color(0xFF1A1A1A),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        shadowColor: neonGreen.withValues(alpha: 0.08),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        elevation: 0,
        selectedItemColor: Color(0xFF181D26),
        unselectedItemColor: Color(0xFF505D71),
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
      ),
    );
  }

  // ─── Dark Theme (Habitly Noir) ─────────────────────────────
  static ThemeData get dark {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.dark(
        primary: const Color(0xFFFFB59A),
        onPrimary: const Color(0xFF5B1B00),
        primaryContainer: neonOrange,
        onPrimaryContainer: const Color(0xFF5C1C00),
        onSurface: const Color(0xFFE2E2E5),
        onSurfaceVariant: darkMutedText,
        surfaceContainer: cardDarkLight,
        surfaceContainerHigh: const Color(0xFF282A2C),
        secondary: neonPurple,
        tertiary: neonCyan,
        surface: surfaceDark,
        error: contrastText(neonPink, cardDarkLight),
      ),
      scaffoldBackgroundColor: surfaceDark,
      pageTransitionsTheme: _opaquePageTransitions,
      inputDecorationTheme: _inputTheme(true),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: neonOrange,
          foregroundColor: Colors.black,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          textStyle: const TextStyle(
            fontFamily: 'InstrumentSans',
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: neonOrange,
          textStyle: const TextStyle(
            fontFamily: 'InstrumentSans',
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      textTheme: ThemeData.dark().textTheme
          .apply(
            fontFamily: 'InstrumentSans',
            fontFamilyFallback: emojiFallback,
          )
          .copyWith(
            // Headlines are upright. These used to be Inter italic (a "POP
            // editorial" experiment), but on the login/splash headlines the
            // slant read as a rendering glitch — "Welcome to MacroSnap"
            // looked tilted. Keep the size/weight, drop the slant.
            displayLarge: const TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
              color: Colors.white,
              fontFamily: 'WixMadeforDisplay',
            ),
            displayMedium: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
              color: Colors.white,
              fontFamily: 'WixMadeforDisplay',
            ),
            headlineLarge: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              fontFamily: 'WixMadeforDisplay',
            ),
            headlineMedium: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              fontFamily: 'InstrumentSans',
            ),
            titleLarge: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Colors.white,
              fontFamily: 'InstrumentSans',
            ),
            titleMedium: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Colors.white,
              fontFamily: 'InstrumentSans',
            ),
            bodyLarge: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: Colors.white70,
              fontFamily: 'InstrumentSans',
            ),
            bodyMedium: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: Colors.white70,
              fontFamily: 'InstrumentSans',
            ),
            labelLarge: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Colors.white,
              fontFamily: 'InstrumentSans',
            ),
          ),
      appBarTheme: const AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        backgroundColor: surfaceDark,
        foregroundColor: Color(0xFFE2E2E5),
        titleTextStyle: TextStyle(
          fontFamily: 'WixMadeforDisplay',
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: Color(0xFFE2E2E5),
        ),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: cardDarkLight,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(24)),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: cardDarkLight,
        modalBackgroundColor: cardDarkLight,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: Color(0xFF8E9196),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Color(0xFF333537),
        contentTextStyle: TextStyle(
          fontFamily: 'InstrumentSans',
          color: Color(0xFFE2E2E5),
        ),
        actionTextColor: Color(0xFFFFB59A),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: cardDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        elevation: 0,
        // POP's active tab is white (not brand-orange) — orange is reserved
        // for the coin/CTA accent, not nav state.
        selectedItemColor: Colors.white,
        unselectedItemColor: Colors.white70,
        type: BottomNavigationBarType.fixed,
        backgroundColor: Color(0xFF121212),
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
