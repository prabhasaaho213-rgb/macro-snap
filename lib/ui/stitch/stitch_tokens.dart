import 'package:flutter/widgets.dart';

/// Design tokens transcribed from `stitch_ui_refactoring_assistant`.
///
/// Every screen in that export declares the same `tailwind.config`, so these
/// are its colours, radii, spacing steps and type ramp — one source instead of
/// a copy per screen.
class StitchTokens {
  StitchTokens._();

  // ─── Palette (exactly the export's `theme.extend.colors`) ──────────────
  static const Color emberOrange = Color(0xFFFF6B2B);
  static const Color macroProtein = Color(0xFFFB7185);
  static const Color macroCarbs = Color(0xFFFBBF24);
  static const Color macroFats = Color(0xFF38BDF8);
  static const Color success = Color(0xFF34D399);
  static const Color primary = Color(0xFFFFB59A);
  static const Color onPrimary = Color(0xFF5B1B00);
  static const Color primaryContainer = Color(0xFFFF6B2B);
  static const Color onPrimaryContainer = Color(0xFF5C1C00);
  static const Color secondary = Color(0xFF7BD0FF);
  static const Color onSecondary = Color(0xFF00354A);
  static const Color secondaryContainer = Color(0xFF00A6E0);
  static const Color onSecondaryContainer = Color(0xFF00374D);
  static const Color tertiary = Color(0xFF71D2FF);
  static const Color onTertiary = Color(0xFF003547);
  static const Color error = Color(0xFFFFB4AB);
  static const Color onError = Color(0xFF690005);
  static const Color errorContainer = Color(0xFF93000A);
  static const Color onErrorContainer = Color(0xFFFFDAD6);
  static const Color background = Color(0xFF000000);
  static const Color onBackground = Color(0xFFFFFFFF);
  static const Color surface = Color(0xFF000000);
  static const Color surfaceContainerLowest = Color(0xFF000000);
  static const Color surfaceContainerLow = Color(0xFF0A0A0A);
  static const Color surfaceContainer = Color(0xFF121212);
  static const Color surfaceContainerHigh = Color(0xFF1C1C1C);
  static const Color surfaceContainerHighest = Color(0xFF262626);
  // All card shells share one surface. The container levels above remain for
  // controls, chips and intentionally nested UI surfaces. Macro tiles use a
  // lower surface so they remain visibly inset inside their parent card.
  static const Color cardSurface = surfaceContainer;
  static const Color macroTileSurface = surfaceContainerLow;
  static const Color onSurface = Color(0xFFFFFFFF);
  static const Color onSurfaceVariant = Color(0xFFD9D9D9);
  static const Color outline = Color(0xFFA6A6A6);
  static const Color outlineVariant = Color(0xFF333333);

  // Popup edges need more separation than the quieter borders on cards.
  static const BorderSide popupBorder = BorderSide(color: Color(0xFF505050));
  static const RoundedRectangleBorder dialogShape = RoundedRectangleBorder(
    borderRadius: borderXl,
    side: popupBorder,
  );
  static const RoundedRectangleBorder sheetShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(radiusXl)),
    side: popupBorder,
  );

  /// A quiet edge and a short highlight inside the top of each card.
  /// The highlight stays within the rounded surface and has no outer glow.
  static BoxDecoration cardDecoration({
    Color color = cardSurface,
    BorderRadiusGeometry? borderRadius = borderLg,
    BoxBorder? border,
    bool showBorder = true,
  }) {
    return BoxDecoration(
      color: color,
      borderRadius: borderRadius,
      border: showBorder ? (border ?? Border.all(color: outlineVariant)) : null,
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color.alphaBlend(const Color(0x14FFFFFF), color),
          Color.alphaBlend(const Color(0x08FFFFFF), color),
          color,
          color,
        ],
        stops: const [0, 0.035, 0.16, 1],
      ),
    );
  }

  // ─── Radii (`theme.extend.borderRadius`) ──────────────────────────────
  static const double radiusSm = 8;
  static const double radiusMd = 12;
  static const double radiusLg = 16;
  static const double radiusXl = 24;
  static const double radiusFull = 9999;

  static const BorderRadius borderSm = BorderRadius.all(Radius.circular(8));
  static const BorderRadius borderMd = BorderRadius.all(Radius.circular(12));
  static const BorderRadius borderLg = BorderRadius.all(Radius.circular(16));
  static const BorderRadius borderXl = BorderRadius.all(Radius.circular(24));

  // ─── Spacing (`theme.extend.spacing`) ─────────────────────────────────
  static const double gutterXs = 4;
  static const double gutterSm = 8;
  static const double gutterMd = 12;
  static const double gutterLg = 16;
  static const double gutterXl = 24;
  static const double pageMargin = 20;

  // ─── Type families (`theme.extend.fontFamily`) ─────────────────────────
  static const String fontDisplay = 'WixMadeforDisplay';
  static const String fontBody = 'InstrumentSans';
  static const String fontMono = 'SplineSansMono';

  // ─── Type ramp (`theme.extend.fontSize`) ──────────────────────────────
  static const TextStyle displayLg = TextStyle(
    fontFamily: fontDisplay,
    fontSize: 40,
    height: 44 / 40,
    letterSpacing: -1,
    fontWeight: FontWeight.w700,
  );

  /// The mobile display step every screen actually uses.
  static const TextStyle displayLgMobile = TextStyle(
    fontFamily: fontDisplay,
    fontSize: 32,
    height: 36 / 32,
    letterSpacing: -0.75,
    fontWeight: FontWeight.w700,
  );

  static const TextStyle headlineLg = TextStyle(
    fontFamily: fontBody,
    fontSize: 28,
    height: 34 / 28,
    letterSpacing: -0.5,
    fontWeight: FontWeight.w700,
  );

  static const TextStyle headlineMd = TextStyle(
    fontFamily: fontBody,
    fontSize: 20,
    height: 26 / 20,
    letterSpacing: -0.25,
    fontWeight: FontWeight.w700,
  );

  static const TextStyle titleLg = TextStyle(
    fontFamily: fontBody,
    fontSize: 17,
    height: 22 / 17,
    letterSpacing: -0.15,
    fontWeight: FontWeight.w700,
  );

  static const TextStyle titleMd = TextStyle(
    fontFamily: fontBody,
    fontSize: 15,
    height: 20 / 15,
    fontWeight: FontWeight.w600,
  );

  static const TextStyle bodyMd = TextStyle(
    fontFamily: fontBody,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w500,
  );

  static const TextStyle labelLg = TextStyle(
    fontFamily: fontBody,
    fontSize: 13,
    height: 16 / 13,
    letterSpacing: 0.1,
    fontWeight: FontWeight.w700,
  );

  static const TextStyle labelSm = TextStyle(
    fontFamily: fontBody,
    fontSize: 12,
    height: 16 / 12,
    letterSpacing: 0.4,
    fontWeight: FontWeight.w600,
  );

  static const TextStyle monoLg = TextStyle(
    fontFamily: fontMono,
    fontSize: 18,
    height: 22 / 18,
    letterSpacing: -0.3,
    fontWeight: FontWeight.w700,
    fontFeatures: tabular,
  );

  static const TextStyle monoSm = TextStyle(
    fontFamily: fontMono,
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w600,
    fontFeatures: tabular,
  );

  /// Tabular figures for every number the export renders in Spline Sans Mono,
  /// so a changing calorie or gram count never shifts the layout.
  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];

  /// Mono style with tabular figures — the export's `tabular-nums` classes.
  static const TextStyle numberSm = TextStyle(
    fontFamily: fontMono,
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w600,
    fontFeatures: tabular,
  );

  static const TextStyle numberLg = TextStyle(
    fontFamily: fontMono,
    fontSize: 18,
    height: 22 / 18,
    letterSpacing: -0.3,
    fontWeight: FontWeight.w700,
    fontFeatures: tabular,
  );
}
