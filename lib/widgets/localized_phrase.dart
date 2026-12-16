import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';

enum AppPhrase {
  uiPhrase9bd3036c459d,
  uiPhrasee8ec4298ce42,
  uiPhrasedef5b03d7ffb,
  uiPhrase39a571af2db2,
  uiPhrase79331dfbc132,
  uiPhrasea005a12dd6e3,
  uiPhrasefe6d1aea6c87,
  uiPhraseed485dc06a19,
  uiPhrasecadce213366e,
  uiPhrase0c663c6bfddf,
  uiPhrase6d3cc6e7c38d,
  uiPhraseec5c88311eb9,
  uiPhrase12dde4ad71ab,
  uiPhrase1cea6ca47555,
  uiPhrase3de2977c8ba3,
  uiPhrase9d2b3f47428e,
  uiPhrase42355b98ccb3,
  uiPhrase083d964f8448,
  uiPhrasebcc7ab3bb6a9,
  uiPhrase23beaa633f97,
  uiPhrase0cc16fbf9fc1,
  uiPhrase8632d180d8ca,
  uiPhraseffd34ade9168,
  uiPhrase511947233965,
  uiPhrase1ba9257aa74f,
  uiPhrase547e826c07cf,
  uiPhrase3150f360a075,
  uiPhrasedbb5d421ffd3,
  uiPhrasef4e5ff6db72d,
  uiPhrase22825b28ba3c,
  uiPhrase1e4158c6b01c,
  uiPhraseeb0fea7e437e,
  uiPhrase260ba924defd,
  uiPhrasef37d7a67b7cc,
  uiPhrasec87b383232c9,
  uiPhrase48bed1f501ae,
  uiPhrase2c12ff06bb4a,
  uiPhrased5763cc0e2ce,
  uiPhrase8adc75c2bba6,
  uiPhrasecda46eabe3b7,
  uiPhrase421c5425cb21,
  uiPhrasebb11f0797dcb,
  uiPhrase8142d5e91a58,
  uiPhrase2e46d8960f35,
  uiPhrase7aeb0b235730;
}

/// Localized text with values supplied by the caller.
class LocalizedPhrase extends StatelessWidget {
  const LocalizedPhrase(this.phrase, this.values, {super.key, this.style,
    this.textAlign, this.maxLines, this.overflow, this.softWrap,
    this.semanticsLabel, this.textDirection});
  final AppPhrase phrase;
  final List<String> values;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;
  final bool? softWrap;
  final String? semanticsLabel;
  final TextDirection? textDirection;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'));
    final text = switch (phrase) {
      AppPhrase.uiPhrase9bd3036c459d => strings.uiPhrase9bd3036c459d(values[0]),
      AppPhrase.uiPhrasee8ec4298ce42 => strings.uiPhrasee8ec4298ce42(values[0], values[1]),
      AppPhrase.uiPhrasedef5b03d7ffb => strings.uiPhrasedef5b03d7ffb(values[0]),
      AppPhrase.uiPhrase39a571af2db2 => strings.uiPhrase39a571af2db2(values[0]),
      AppPhrase.uiPhrase79331dfbc132 => strings.uiPhrase79331dfbc132(values[0]),
      AppPhrase.uiPhrasea005a12dd6e3 => strings.uiPhrasea005a12dd6e3(values[0], values[1]),
      AppPhrase.uiPhrasefe6d1aea6c87 => strings.uiPhrasefe6d1aea6c87(values[0]),
      AppPhrase.uiPhraseed485dc06a19 => strings.uiPhraseed485dc06a19(values[0]),
      AppPhrase.uiPhrasecadce213366e => strings.uiPhrasecadce213366e(values[0]),
      AppPhrase.uiPhrase0c663c6bfddf => strings.uiPhrase0c663c6bfddf(values[0]),
      AppPhrase.uiPhrase6d3cc6e7c38d => strings.uiPhrase6d3cc6e7c38d(values[0]),
      AppPhrase.uiPhraseec5c88311eb9 => strings.uiPhraseec5c88311eb9(values[0]),
      AppPhrase.uiPhrase12dde4ad71ab => strings.uiPhrase12dde4ad71ab(values[0]),
      AppPhrase.uiPhrase1cea6ca47555 => strings.uiPhrase1cea6ca47555(values[0]),
      AppPhrase.uiPhrase3de2977c8ba3 => strings.uiPhrase3de2977c8ba3(values[0], values[1]),
      AppPhrase.uiPhrase9d2b3f47428e => strings.uiPhrase9d2b3f47428e(values[0]),
      AppPhrase.uiPhrase42355b98ccb3 => strings.uiPhrase42355b98ccb3(values[0], values[1]),
      AppPhrase.uiPhrase083d964f8448 => strings.uiPhrase083d964f8448(values[0]),
      AppPhrase.uiPhrasebcc7ab3bb6a9 => strings.uiPhrasebcc7ab3bb6a9(values[0]),
      AppPhrase.uiPhrase23beaa633f97 => strings.uiPhrase23beaa633f97(values[0]),
      AppPhrase.uiPhrase0cc16fbf9fc1 => strings.uiPhrase0cc16fbf9fc1(values[0], values[1]),
      AppPhrase.uiPhrase8632d180d8ca => strings.uiPhrase8632d180d8ca(values[0]),
      AppPhrase.uiPhraseffd34ade9168 => strings.uiPhraseffd34ade9168(values[0]),
      AppPhrase.uiPhrase511947233965 => strings.uiPhrase511947233965(values[0]),
      AppPhrase.uiPhrase1ba9257aa74f => strings.uiPhrase1ba9257aa74f(values[0]),
      AppPhrase.uiPhrase547e826c07cf => strings.uiPhrase547e826c07cf(values[0]),
      AppPhrase.uiPhrase3150f360a075 => strings.uiPhrase3150f360a075(values[0]),
      AppPhrase.uiPhrasedbb5d421ffd3 => strings.uiPhrasedbb5d421ffd3(values[0], values[1]),
      AppPhrase.uiPhrasef4e5ff6db72d => strings.uiPhrasef4e5ff6db72d(values[0]),
      AppPhrase.uiPhrase22825b28ba3c => strings.uiPhrase22825b28ba3c(values[0]),
      AppPhrase.uiPhrase1e4158c6b01c => strings.uiPhrase1e4158c6b01c(values[0]),
      AppPhrase.uiPhraseeb0fea7e437e => strings.uiPhraseeb0fea7e437e(values[0], values[1]),
      AppPhrase.uiPhrase260ba924defd => strings.uiPhrase260ba924defd(values[0]),
      AppPhrase.uiPhrasef37d7a67b7cc => strings.uiPhrasef37d7a67b7cc(values[0], values[1]),
      AppPhrase.uiPhrasec87b383232c9 => strings.uiPhrasec87b383232c9(values[0]),
      AppPhrase.uiPhrase48bed1f501ae => strings.uiPhrase48bed1f501ae(values[0]),
      AppPhrase.uiPhrase2c12ff06bb4a => strings.uiPhrase2c12ff06bb4a(values[0], values[1], values[2]),
      AppPhrase.uiPhrased5763cc0e2ce => strings.uiPhrased5763cc0e2ce(values[0]),
      AppPhrase.uiPhrase8adc75c2bba6 => strings.uiPhrase8adc75c2bba6(values[0], values[1]),
      AppPhrase.uiPhrasecda46eabe3b7 => strings.uiPhrasecda46eabe3b7(values[0]),
      AppPhrase.uiPhrase421c5425cb21 => strings.uiPhrase421c5425cb21(values[0]),
      AppPhrase.uiPhrasebb11f0797dcb => strings.uiPhrasebb11f0797dcb(values[0], values[1], values[2]),
      AppPhrase.uiPhrase8142d5e91a58 => strings.uiPhrase8142d5e91a58(values[0]),
      AppPhrase.uiPhrase2e46d8960f35 => strings.uiPhrase2e46d8960f35(values[0]),
      AppPhrase.uiPhrase7aeb0b235730 => strings.uiPhrase7aeb0b235730(values[0]),
    };
    return Text(text, style: style, textAlign: textAlign, maxLines: maxLines,
      overflow: overflow, softWrap: softWrap, semanticsLabel: semanticsLabel,
      textDirection: textDirection);
  }
}
