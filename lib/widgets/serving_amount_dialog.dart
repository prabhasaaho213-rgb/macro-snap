import 'localized_text.dart';
import 'package:flutter/material.dart';

/// Cups and slices vary by food. Ask for the weight of one serving unit.
class ServingAmountDialog extends StatefulWidget {
  const ServingAmountDialog({
    super.key,
    required this.initialGrams,
    this.initialUnit = 'g',
  });
  final int initialGrams;
  final String initialUnit;
  @override
  State<ServingAmountDialog> createState() => _ServingAmountDialogState();
}

class _ServingAmountDialogState extends State<ServingAmountDialog> {
  late String _unit = widget.initialUnit;
  late final _amount = TextEditingController(
    text: _unit == 'g'
        ? '${widget.initialGrams}'
        : _unit == 'oz'
        ? (widget.initialGrams / 28.349523125).toStringAsFixed(2)
        : '1',
  );
  final _unitGrams = TextEditingController();
  String? _error;
  @override
  void dispose() {
    _amount.dispose();
    _unitGrams.dispose();
    super.dispose();
  }

  void _save() {
    final amount = double.tryParse(_amount.text);
    final factor = switch (_unit) {
      'g' => 1.0,
      'oz' => 28.349523125,
      _ => double.tryParse(_unitGrams.text) ?? 0,
    };
    final grams = (amount ?? 0) * factor;
    if (!grams.isFinite || grams < 1 || grams > 5000 || factor <= 0) {
      setState(
        () => _error = 'Enter a valid amount and weight (1–5000 g total).',
      );
      return;
    }
    Navigator.pop(context, grams.round());
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const LocalizedText(AppText.servingUnits),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButton<String>(
            value: _unit,
            isExpanded: true,
            items: const [
              DropdownMenuItem(value: 'g', child: LocalizedText(AppText.grams)),
              DropdownMenuItem(
                value: 'oz',
                child: LocalizedText(AppText.ouncesWeight),
              ),
              DropdownMenuItem(
                value: 'cup',
                child: LocalizedText(AppText.cups),
              ),
              DropdownMenuItem(
                value: 'slice',
                child: LocalizedText(AppText.slices),
              ),
            ],
            onChanged: (v) => setState(() {
              _unit = v!;
              _amount.text = _unit == 'g'
                  ? '${widget.initialGrams}'
                  : _unit == 'oz'
                  ? (widget.initialGrams / 28.349523125).toStringAsFixed(2)
                  : '1';
              _error = null;
            }),
          ),
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: appLabel(context, AppText.amount),
            ),
          ),
          if (_unit == 'cup' || _unit == 'slice')
            TextField(
              controller: _unitGrams,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Grams per $_unit',
                helperText: appLabel(context, AppText.uiLabel283eed2876c3),
              ),
            ),
          if (_error != null)
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const LocalizedText(AppText.cancel),
      ),
      FilledButton(onPressed: _save, child: const LocalizedText(AppText.apply)),
    ],
  );
}
