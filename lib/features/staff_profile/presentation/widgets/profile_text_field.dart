import 'package:flutter/material.dart';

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
    style: const TextStyle(color: Colors.white),
    decoration: InputDecoration(
      labelText: label,
      helperText: helperText,
      helperStyle: const TextStyle(color: Color(0xFF8795A3)),
      prefixIcon: Icon(icon, color: const Color(0xFFD4A359)),
      filled: true,
      fillColor: const Color(0xFF17212B),
      labelStyle: const TextStyle(color: Color(0xFF9AA8B6)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFF2B3947))),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFD4A359))),
      errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Colors.redAccent)),
      focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Colors.redAccent)),
    ),
  );
}
