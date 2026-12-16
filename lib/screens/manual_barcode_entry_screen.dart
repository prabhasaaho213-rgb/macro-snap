import '../widgets/localized_phrase.dart';
import '../widgets/localized_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ui/stitch/stitch_widgets.dart';
import '../ui/stitch/stitch_tokens.dart';
import '../services/barcode_db.dart';
import '../services/food_catalog.dart';

/// Manual nutrition entry for a scanned barcode no database knows.
///
/// This used to be an `AlertDialog` opened straight from the scanner callback,
/// with three squeezed side-by-side fields labelled "Pro…", "Car…", "Fat…".
/// The dialog never took typed input on device, so the scan dead-ended twice:
/// the product was unknown AND the only way to add it did not accept text.
///
/// It is a full page now — an opaque route, a real `Scaffold`, full-width
/// fields and a form — which is the reliable way to get a keyboard on screen
/// and gives the numbers room to be readable. Returns a [BarcodeFood] (per
/// 100 g, matching how barcode results are logged) or null on cancel.
class ManualBarcodeEntryScreen extends StatefulWidget {
  const ManualBarcodeEntryScreen({super.key, required this.barcode});

  final String barcode;

  @override
  State<ManualBarcodeEntryScreen> createState() =>
      _ManualBarcodeEntryScreenState();
}

class _ManualBarcodeEntryScreenState extends State<ManualBarcodeEntryScreen> {
  bool _contribute = false;
  bool _saving = false;
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _calCtrl = TextEditingController();
  final _proteinCtrl = TextEditingController();
  final _carbsCtrl = TextEditingController();
  final _fatsCtrl = TextEditingController();
  final _fiberCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _calCtrl.dispose();
    _proteinCtrl.dispose();
    _carbsCtrl.dispose();
    _fatsCtrl.dispose();
    _fiberCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final food = BarcodeFood(
      barcode: widget.barcode,
      name: _nameCtrl.text.trim(),
      brand: 'Manual Entry',
      // The field allows decimals and the validator accepts them, so parsing
      // this as an int turned "380.5" into 0 kcal with no warning.
      caloriesPer100g: (double.tryParse(_calCtrl.text.trim()) ?? 0).round(),
      proteinPer100g: double.tryParse(_proteinCtrl.text.trim()) ?? 0,
      carbsPer100g: double.tryParse(_carbsCtrl.text.trim()) ?? 0,
      fatsPer100g: double.tryParse(_fatsCtrl.text.trim()) ?? 0,
      fiberPer100g: double.tryParse(_fiberCtrl.text.trim()) ?? 0,
    );
    if (_contribute) {
      setState(() => _saving = true);
      final submitted = await FoodCatalog.submit(food);
      if (!mounted) return;
      setState(() => _saving = false);
      if (!submitted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: LocalizedText(AppText.uiSubmissionFailedRetryOrTurnOffSharing220544)));
        return;
      }
    }
    if (mounted) Navigator.pop(context, food);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: StitchTokens.surface,
      appBar: AppBar(
        backgroundColor: StitchTokens.surface,
        titleTextStyle: StitchTokens.headlineMd,
        title: const LocalizedText(AppText.uiAddThisProduct285d2d),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              StitchSurface.hero(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const LocalizedText(AppText.uiUnknownBarcode4c9c86, style: StitchTokens.titleLg),
                    const SizedBox(height: StitchTokens.gutterSm),
                    LocalizedPhrase(AppPhrase.uiPhrasef4e5ff6db72d, [widget.barcode.toString()],
                      style: StitchTokens.bodyMd.copyWith(
                        color: StitchTokens.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _nameCtrl,
                autofocus: true,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: appLabel(context, AppText.uiLabel9a9269cb981f),
                  hintText: appLabel(context, AppText.uiLabel13aa30b185d5),
                  filled: true,
                  fillColor: StitchTokens.surfaceContainer,
                  labelStyle: TextStyle(color: StitchTokens.onSurfaceVariant),
                  hintStyle: TextStyle(color: StitchTokens.onSurfaceVariant),
                  border: OutlineInputBorder(
                    borderRadius: StitchTokens.borderMd,
                    borderSide: BorderSide(color: StitchTokens.outlineVariant),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: StitchTokens.borderMd,
                    borderSide: BorderSide(color: StitchTokens.outlineVariant),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: StitchTokens.borderMd,
                    borderSide: BorderSide(
                      color: StitchTokens.emberOrange,
                      width: 1.5,
                    ),
                  ),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Name is required' : null,
              ),
              const SizedBox(height: 14),
              _NumberField(
                controller: _calCtrl,
                label: appLabel(context, AppText.uiLabeldc2bd3b08313),
                hint: 'e.g. 380',
                formKey: _formKey,
                requiredField: true,
              ),
              const SizedBox(height: 14),
              _NumberField(
                controller: _proteinCtrl,
                label: appLabel(context, AppText.uiLabel127b293e30b2),
                hint: 'e.g. 8',
                formKey: _formKey,
              ),
              const SizedBox(height: 14),
              _NumberField(
                controller: _carbsCtrl,
                label: appLabel(context, AppText.uiLabel03fd3bdab42c),
                hint: 'e.g. 60',
                formKey: _formKey,
              ),
              const SizedBox(height: 14),
              _NumberField(
                controller: _fatsCtrl,
                label: appLabel(context, AppText.uiLabel638cc81d1c23),
                hint: 'e.g. 11',
                formKey: _formKey,
              ),
              const SizedBox(height: 14),
              _NumberField(
                controller: _fiberCtrl,
                label: appLabel(context, AppText.uiLabel824f5a19f7fe),
                hint: 'e.g. 2',
                formKey: _formKey,
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const LocalizedText(AppText.uiSubmitProductForReviewb947b4),
                subtitle: const LocalizedText(AppText.uiShareTheBarcodeNameAndNutritionValues7ef7f5),
                value: _contribute,
                onChanged: _saving ? null : (value) => setState(() => _contribute = value ?? false),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 54,
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: StitchTokens.emberOrange,
                    foregroundColor: StitchTokens.onPrimaryContainer,
                    shape: const StadiumBorder(),
                  ),
                  child: const LocalizedText(AppText.uiUseTheseValuesba1740,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              Center(
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const LocalizedText(AppText.cancel),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One full-width numeric field. Decimals are allowed (protein is 3.5 g, not
/// 3), but negative numbers and letters are refused at the keyboard, so the
/// parser in [_save] only ever sees digits and a dot.
class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.formKey,
    this.requiredField = false,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final GlobalKey<FormState> formKey;
  final bool requiredField;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: TextInputAction.next,
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        filled: true,
        fillColor: StitchTokens.surfaceContainer,
        labelStyle: const TextStyle(color: StitchTokens.onSurfaceVariant),
        hintStyle: const TextStyle(color: StitchTokens.onSurfaceVariant),
        border: OutlineInputBorder(
          borderRadius: StitchTokens.borderMd,
          borderSide: const BorderSide(color: StitchTokens.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: StitchTokens.borderMd,
          borderSide: const BorderSide(color: StitchTokens.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: StitchTokens.borderMd,
          borderSide: const BorderSide(
            color: StitchTokens.emberOrange,
            width: 1.5,
          ),
        ),
      ),
      validator: (v) {
        final text = v?.trim() ?? '';
        if (text.isEmpty) {
          return requiredField ? 'Calories are required' : null;
        }
        return double.tryParse(text) == null ? 'Numbers only' : null;
      },
    );
  }
}
