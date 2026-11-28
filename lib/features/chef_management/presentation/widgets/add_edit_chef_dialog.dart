import 'package:goodfood_ecosystem/core/theme/light_colors.dart';
import 'package:goodfood_ecosystem/core/widgets/app_snack_bar.dart';
import 'package:goodfood_ecosystem/core/localization/goodfood_localizations.dart';
import 'package:flutter/material.dart';
import 'package:goodfood_ecosystem/features/auth/data/model/user_model.dart';
import '../../../../core/constants/app_colors.dart';

class AddEditChefDialog extends StatefulWidget {
  final UserModel? chefToEdit;
  final Future<String?> Function(UserModel, String?) onSave;

  const AddEditChefDialog({super.key, this.chefToEdit, required this.onSave});

  static Future<void> show(
    BuildContext context, {
    UserModel? chefToEdit,
    required Future<String?> Function(UserModel, String?) onSave,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) =>
          AddEditChefDialog(chefToEdit: chefToEdit, onSave: onSave),
    );
  }

  @override
  State<AddEditChefDialog> createState() => _AddEditChefDialogState();
}

class _AddEditChefDialogState extends State<AddEditChefDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _emailController;
  late TextEditingController _phoneController;
  late TextEditingController _passwordController;
  late bool _isActive;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.chefToEdit?.name ?? '',
    );
    _emailController = TextEditingController(
      text: widget.chefToEdit?.email ?? '',
    );
    _phoneController = TextEditingController(
      text: widget.chefToEdit?.phone ?? '',
    );
    _passwordController = TextEditingController();
    _isActive = widget.chefToEdit?.status == AccountStatus.Active;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    setState(() => _error = null);
    if (_formKey.currentState?.validate() ?? false) {
      final updatedChef = UserModel(
        uid:
            widget.chefToEdit?.uid ??
            DateTime.now().millisecondsSinceEpoch.toString(),
        name: _nameController.text.trim(),
        email: _emailController.text.trim(),
        phone: _phoneController.text.trim().isNotEmpty
            ? _phoneController.text.trim()
            : null,
        role: Role.Chef, // Role is always Chef
        status: _isActive ? AccountStatus.Active : AccountStatus.Inactive,
        imgUrl: null, // No avatar photos
        startDate: widget.chefToEdit?.startDate ?? DateTime.now(),
      );

      setState(() => _saving = true);
      final error = await widget.onSave(updatedChef, _passwordController.text);
      if (!mounted) return;
      if (error == null) {
        Navigator.of(context).pop();
      } else {
        setState(() {
          _saving = false;
          _error = error;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isEditing = widget.chefToEdit != null;

    return Container(
      padding: EdgeInsets.fromLTRB(20, 20, 20, bottomInset + 24),
      decoration: BoxDecoration(
        color: const Color(0xFF161820).inTheme(context, LightColors.surface),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(
            color: const Color(0xFF2B2F3D).inTheme(context, LightColors.border),
            width: 1,
          ),
        ),
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Handle bar
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24.inTheme(context, LightColors.border),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // Title
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  AppText(
                    isEditing ? 'Edit Chef' : 'Add New Chef',
                    style: TextStyle(
                      color: AppColors.textWhite.inTheme(
                        context,
                        LightColors.text,
                      ),
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.close,
                      color: AppColors.textMuted.inTheme(
                        context,
                        LightColors.secondaryText,
                      ),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Chef Name
              AppText(
                'Full Name',
                style: TextStyle(
                  color: AppColors.textMuted.inTheme(
                    context,
                    LightColors.secondaryText,
                  ),
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _nameController,
                style: TextStyle(
                  color: Colors.white.inTheme(context, LightColors.text),
                ),
                decoration: _inputDecoration(
                  hint: 'e.g. Ahmed Hassan',
                  icon: Icons.person_outline,
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return context.tr('Please enter chef name');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Chef Email
              AppText(
                'Email Address',
                style: TextStyle(
                  color: AppColors.textMuted.inTheme(
                    context,
                    LightColors.secondaryText,
                  ),
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                style: TextStyle(
                  color: Colors.white.inTheme(context, LightColors.text),
                ),
                decoration: _inputDecoration(
                  hint: 'e.g. ahmed.hassan@restaurant.com',
                  icon: Icons.mail_outline,
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return context.tr('Please enter an email');
                  }
                  if (!val.contains('@') || !val.contains('.')) {
                    return context.tr('Please enter a valid email address');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Chef Phone
              AppText(
                'Phone Number',
                style: TextStyle(
                  color: AppColors.textMuted.inTheme(
                    context,
                    LightColors.secondaryText,
                  ),
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                style: TextStyle(
                  color: Colors.white.inTheme(context, LightColors.text),
                ),
                decoration: _inputDecoration(
                  hint: 'e.g. +20 100 123 4567',
                  icon: Icons.phone_outlined,
                ),
              ),
              if (!isEditing) ...[
                AppText(
                  'Password',
                  style: TextStyle(
                    color: AppColors.textMuted.inTheme(
                      context,
                      LightColors.secondaryText,
                    ),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _passwordController,
                  obscureText: true,
                  style: TextStyle(
                    color: Colors.white.inTheme(context, LightColors.text),
                  ),
                  decoration: _inputDecoration(
                    hint: 'At least 6 characters',
                    icon: Icons.lock_outline,
                  ),
                  validator: (value) => (value == null || value.length < 6)
                      ? 'Password must be at least 6 characters'
                      : null,
                ),
                const SizedBox(height: 18),
              ],

              // Status Switch
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.cardBackground.inTheme(
                    context,
                    LightColors.surface,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.cardBorder.inTheme(
                      context,
                      LightColors.border,
                    ),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: _isActive
                                ? AppColors.activeGreen.inTheme(
                                    context,
                                    LightColors.success,
                                  )
                                : AppColors.inactiveRed.inTheme(
                                    context,
                                    LightColors.error,
                                  ),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 10),
                        AppText(
                          _isActive ? 'Active Chef' : 'Inactive Chef',
                          style: TextStyle(
                            color: _isActive
                                ? AppColors.activeGreen.inTheme(
                                    context,
                                    LightColors.success,
                                  )
                                : AppColors.inactiveRed.inTheme(
                                    context,
                                    LightColors.error,
                                  ),
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                    Switch.adaptive(
                      value: _isActive,
                      activeTrackColor: AppColors.activeGreenBg.inTheme(
                        context,
                        LightColors.secondarySurface,
                      ),
                      activeThumbColor: AppColors.activeGreen.inTheme(
                        context,
                        LightColors.success,
                      ),
                      inactiveThumbColor: AppColors.inactiveRed.inTheme(
                        context,
                        LightColors.error,
                      ),
                      inactiveTrackColor: AppColors.inactiveRedBg.inTheme(
                        context,
                        LightColors.secondarySurface,
                      ),
                      onChanged: (val) => setState(() => _isActive = val),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 26),

              if (_error != null) ...[
                AppInlineFeedback(_error!),
                const SizedBox(height: 10),
              ],

              // Submit Button
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _saving ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryGold.inTheme(
                      context,
                      LightColors.gold,
                    ),
                    foregroundColor: AppColors.addChefText.inTheme(
                      context,
                      LightColors.onGold,
                    ),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(26),
                    ),
                  ),
                  child: AppText(
                    isEditing ? 'Save Changes' : 'Add Chef',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
  }) {
    return InputDecoration(
      filled: true,
      fillColor: AppColors.inputBackground.inTheme(
        context,
        LightColors.secondarySurface,
      ),
      hintText: context.tr(hint),
      hintStyle: TextStyle(
        color: AppColors.textPlaceholder.inTheme(
          context,
          LightColors.secondaryText,
        ),
        fontSize: 14,
      ),
      prefixIcon: Icon(
        icon,
        color: AppColors.textMuted.inTheme(context, LightColors.secondaryText),
        size: 20,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: AppColors.inputBorder.inTheme(context, LightColors.border),
          width: 1,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: AppColors.primaryGold.inTheme(context, LightColors.goldText),
          width: 1.5,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: AppColors.inactiveRed.inTheme(context, LightColors.error),
          width: 1,
        ),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: AppColors.inactiveRed.inTheme(context, LightColors.error),
          width: 1.5,
        ),
      ),
    );
  }
}
