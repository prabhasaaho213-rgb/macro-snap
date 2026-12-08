import 'package:flutter/material.dart';
import '../ui/stitch/stitch_tokens.dart';

class AppTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? hint;
  final TextInputType? keyboardType;
  final Widget? prefixIcon;
  final Widget? suffixIcon;

  const AppTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.keyboardType,
    this.prefixIcon,
    this.suffixIcon,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      style: TextStyle(fontSize: 15, color: StitchTokens.onSurface),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        hintStyle: const TextStyle(color: StitchTokens.onSurfaceVariant),
        prefixIcon: prefixIcon,
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: StitchTokens.surfaceContainer,
        border: OutlineInputBorder(
          borderRadius: StitchTokens.borderMd,
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: StitchTokens.borderMd,
          borderSide: const BorderSide(color: StitchTokens.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: StitchTokens.borderMd,
          borderSide: const BorderSide(
            color: StitchTokens.emberOrange,
            width: 2,
          ),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 18,
        ),
        labelStyle: TextStyle(
          fontSize: 14,
          color: StitchTokens.onSurfaceVariant,
        ),
      ),
    );
  }
}
