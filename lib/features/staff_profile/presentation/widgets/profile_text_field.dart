import 'package:flutter/material.dart';
import '../../../../core/theme/light_colors.dart';
import '../../../../core/localization/goodfood_localizations.dart';

class ProfileTextField extends StatelessWidget {
  const ProfileTextField({super.key, required this.controller, required this.label, required this.icon, this.keyboardType, this.readOnly = false, this.enabled = true, this.validator, this.helperText, this.onChanged});
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final TextInputType? keyboardType;
  final bool readOnly;
  final bool enabled;
  final String? Function(String?)? validator;
  final String? helperText;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    readOnly: readOnly,
    enabled: enabled,
    keyboardType: keyboardType,
    validator: validator,
    onChanged: onChanged,
    style: TextStyle(color: Colors.white.inTheme(context, LightColors.text)),
    decoration: InputDecoration(
      labelText: context.tr(label),
      helperText: helperText == null ? null : context.tr(helperText!),
      helperStyle: TextStyle(color: const Color(0xFF8795A3).inTheme(context, LightColors.secondaryText)),
      prefixIcon: Icon(icon, color: const Color(0xFFD4A359).inTheme(context, LightColors.goldText)),
      filled: true,
      fillColor: const Color(0xFF17212B).inTheme(context, LightColors.surface),
      labelStyle: TextStyle(color: const Color(0xFF9AA8B6).inTheme(context, LightColors.secondaryText)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: const Color(0xFF2B3947).inTheme(context, LightColors.border))),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: const Color(0xFFD4A359).inTheme(context, LightColors.goldText))),
      errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: Colors.redAccent.inTheme(context, LightColors.error))),
      focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: Colors.redAccent.inTheme(context, LightColors.error))),
    ),
  );
}
