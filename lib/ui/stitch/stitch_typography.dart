import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'stitch_tokens.dart';

typedef _GoogleTypeface = TextStyle Function({TextStyle? textStyle});

/// The Stitch type ramp with local Google Fonts resources.
abstract final class StitchTypography {
  static const emojiFallback = [
    'Noto Color Emoji',
    'Apple Color Emoji',
    'Segoe UI Emoji',
  ];

  static final displayLg = _display(StitchTokens.displayLg);
  static final displayLgMobile = _display(StitchTokens.displayLgMobile);
  static final avatarInitials = _display(StitchTokens.headlineMd);
  static final headlineLg = _instrument(StitchTokens.headlineLg);
  static final headlineMd = _instrument(StitchTokens.headlineMd);
  static final titleLg = _instrument(StitchTokens.titleLg);
  static final titleMd = _instrument(StitchTokens.titleMd);
  static final bodyMd = _instrument(StitchTokens.bodyMd);
  static final labelLg = _instrument(StitchTokens.labelLg);
  static final labelSm = _instrument(StitchTokens.labelSm);
  static final numberLg = _mono(StitchTokens.numberLg);
  static final numberSm = _mono(StitchTokens.numberSm);

  static TextStyle _display(TextStyle token) =>
      _local(GoogleFonts.wixMadeforDisplay, token, StitchTokens.fontDisplay);

  static TextStyle _instrument(TextStyle token) =>
      _local(GoogleFonts.instrumentSans, token, StitchTokens.fontBody);

  static TextStyle _mono(TextStyle token) =>
      _local(GoogleFonts.splineSansMono, token, StitchTokens.fontMono);

  static TextStyle _local(
    _GoogleTypeface typeface,
    TextStyle token,
    String fallback,
  ) {
    GoogleFonts.config.allowRuntimeFetching = false;
    return typeface(
      textStyle: token,
    ).copyWith(fontFamilyFallback: [fallback, 'Inter', ...emojiFallback]);
  }
}
