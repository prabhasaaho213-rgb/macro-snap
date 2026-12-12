import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:macro_snap/core/theme.dart';
import 'package:macro_snap/ui/stitch/stitch_typography.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Stitch surfaces keep their colors at rest and while scrolling', () {
    final theme = MacroSnapTheme.dark;
    final colors = theme.colorScheme;
    expect(theme.scaffoldBackgroundColor, const Color(0xff000000));
    expect(colors.primary, const Color(0xffff6b2b));
    expect(colors.secondary, const Color(0xff7bd0ff));
    expect(colors.surface, const Color(0xff000000));
    expect(colors.surfaceContainerLowest, const Color(0xff000000));
    expect(colors.surfaceContainerLow, const Color(0xff0a0a0a));
    expect(colors.surfaceContainer, const Color(0xff121212));
    expect(colors.surfaceContainerHigh, const Color(0xff1c1c1c));
    expect(colors.surfaceContainerHighest, const Color(0xff262626));
    expect(colors.onBackground, const Color(0xffffffff));
    expect(colors.onSurface, const Color(0xffffffff));
    expect(colors.onSurfaceVariant, const Color(0xffd9d9d9));
    expect(colors.outline, const Color(0xffa6a6a6));
    expect(colors.outlineVariant, const Color(0xff333333));
    expect(theme.cardTheme.color, const Color(0xff121212));
    expect(
      (theme.cardTheme.shape as RoundedRectangleBorder).side.color,
      const Color(0xff333333),
    );
    expect(MacroSnapTheme.macroProtein, const Color(0xfffb7185));
    expect(MacroSnapTheme.macroCarbs, const Color(0xfffbbf24));
    expect(MacroSnapTheme.macroFats, const Color(0xff38bdf8));

    for (final variant in [theme, MacroSnapTheme.light]) {
      expect(variant.cardTheme.surfaceTintColor, Colors.transparent);
      expect(variant.cardTheme.elevation, 0);
      expect(variant.appBarTheme.surfaceTintColor, Colors.transparent);
      expect(variant.appBarTheme.elevation, 0);
      expect(variant.appBarTheme.scrolledUnderElevation, 0);
      expect(variant.dialogTheme.surfaceTintColor, Colors.transparent);
      expect(variant.dialogTheme.elevation, 0);
      expect(variant.bottomSheetTheme.surfaceTintColor, Colors.transparent);
      expect(variant.bottomSheetTheme.elevation, 0);
      expect(variant.bottomSheetTheme.modalElevation, 0);
      expect(
        variant.filledButtonTheme.style?.shape?.resolve({}),
        isA<StadiumBorder>(),
      );
    }
  });

  test(
    'the Stitch Google Fonts load from assets with tabular numbers',
    () async {
      final theme = MacroSnapTheme.dark;
      expect(
        theme.textTheme.displayLarge?.fontFamily,
        startsWith('WixMadeforDisplay_'),
      );
      expect(
        theme.textTheme.headlineLarge?.fontFamily,
        startsWith('InstrumentSans_'),
      );
      expect(
        theme.textTheme.bodyMedium?.fontFamily,
        startsWith('InstrumentSans_'),
      );
      expect(
        StitchTypography.numberLg.fontFamily,
        startsWith('SplineSansMono_'),
      );
      expect(
        StitchTypography.numberSm.fontFamily,
        startsWith('SplineSansMono_'),
      );
      expect(
        StitchTypography.numberLg.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
      expect(
        StitchTypography.numberSm.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
      expect(GoogleFonts.config.allowRuntimeFetching, isFalse);
      await GoogleFonts.pendingFonts();
    },
  );
}
