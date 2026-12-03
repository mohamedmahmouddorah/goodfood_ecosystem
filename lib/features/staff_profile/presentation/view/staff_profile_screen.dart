import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../../auth/presentation/view_model/auth_cubit.dart';

import '../../../menu/data/services/meal_image_storage_service.dart';
import '../../data/data_sources/staff_profile_remote_data_source.dart';
import '../../data/repositories/staff_profile_repository_impl.dart';
import '../../domain/use_cases/get_staff_profile.dart';
import '../../domain/use_cases/update_staff_profile.dart';
import '../cubit/staff_profile_cubit.dart';
import '../cubit/staff_profile_state.dart';
import '../widgets/profile_header.dart';
import '../widgets/profile_text_field.dart';
import '../../../../core/theme/light_colors.dart';
import '../../../../core/localization/goodfood_localizations.dart';
import '../../../../core/widgets/language_toggle.dart';
import '../../../../core/widgets/theme_toggle.dart';

class StaffProfileScreen extends StatelessWidget {
  const StaffProfileScreen({super.key, required this.role});
  final String role;

  @override
  Widget build(BuildContext context) {
    final repository = StaffProfileRepositoryImpl(StaffProfileRemoteDataSource());
    return BlocProvider(
      create: (_) => StaffProfileCubit(
        getProfile: GetStaffProfile(repository),
        updateProfile: UpdateStaffProfile(repository),
      )..load(role),
      child: _StaffProfileView(role: role),
    );
  }
}

class _StaffProfileView extends StatefulWidget {
  const _StaffProfileView({required this.role});
  final String role;

  @override
  State<_StaffProfileView> createState() => _StaffProfileViewState();
}

class _StaffProfileViewState extends State<_StaffProfileView> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  String _photoUrl = '';
  String? _boundUid;
  Uint8List? _pickedPhotoBytes;
  bool _isEditing = false;
  bool _isUploadingPhoto = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  void _syncProfile(StaffProfileState state) {
    final profile = state.profile;
    if (profile == null || profile.uid == _boundUid) return;
    _boundUid = profile.uid;
    _name.text = profile.name;
    _phone.text = profile.phone;
    _email.text = profile.email;
    _photoUrl = profile.photoUrl;
  }

  void _cancelEditing(StaffProfileState state) {
    final profile = state.profile;
    if (profile != null) {
      _name.text = profile.name;
      _phone.text = profile.phone;
      _email.text = profile.email;
      _photoUrl = profile.photoUrl;
    }
    setState(() {
      _pickedPhotoBytes = null;
      _isEditing = false;
    });
  }

  Future<void> _pickProfilePhoto() async {
    if (_isUploadingPhoto) return;
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (!mounted || picked == null) return;

      final extension = picked.name.contains('.')
          ? picked.name.split('.').last.toLowerCase()
          : 'jpg';
      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty || bytes.length > ImgBbMealImageStorageService.maxImageSize) {
        _showMessage('Choose an image smaller than 5 MB.');
        return;
      }
      if (!const {'jpg', 'jpeg', 'png', 'webp'}.contains(extension)) {
        _showMessage('Choose a JPG, PNG, or WEBP image.');
        return;
      }

      setState(() => _isUploadingPhoto = true);
      final url = await ImgBbMealImageStorageService().upload(
        PickedMealImage(
          bytes: bytes,
          extension: extension,
          fileName: picked.name,
        ),
      );
      if (!mounted) return;
      setState(() {
        _photoUrl = url;
        _pickedPhotoBytes = bytes;
      });
      _showMessage('Profile photo uploaded. Save changes to apply it.');
    } catch (error) {
      if (mounted) _showMessage('Could not upload the selected photo: $error');
    } finally {
      if (mounted) setState(() => _isUploadingPhoto = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(context.tr(message))));
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _isUploadingPhoto) return;
    final ok = await context.read<StaffProfileCubit>().save(
      role: widget.role,
      name: _name.text,
      phone: _phone.text,
      photoUrl: _photoUrl,
    );
    if (!mounted) return;
    if (ok) {
      setState(() {
        _isEditing = false;
        _pickedPhotoBytes = null;
      });
      _showMessage('Profile updated successfully.');
    }
  }

  Future<void> _logout() async {
    try {
      await context.read<AuthCubit>().logout();
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true)
          .pushNamedAndRemoveUntil('/login', (_) => false);
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        message: 'Could not sign out.',
        kind: FeedbackKind.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF0D141C).inTheme(context, LightColors.background),
    appBar: AppBar(
      backgroundColor: const Color(0xFF0D141C).inTheme(context, LightColors.background),
      foregroundColor: Colors.white.inTheme(context, LightColors.text),
      elevation: 0,
      title: Text(context.tr('My Profile'), style: const TextStyle(fontWeight: FontWeight.w700)),
      actions: [
        BlocBuilder<StaffProfileCubit, StaffProfileState>(
          builder: (context, state) {
            if (state.profile == null) return const SizedBox.shrink();
            return IconButton(
              tooltip: context.tr(_isEditing ? 'Cancel editing' : 'Edit profile'),
              onPressed: state.status == StaffProfileStatus.saving || _isUploadingPhoto
                  ? null
                  : () {
                      if (_isEditing) {
                        _cancelEditing(state);
                      } else {
                        setState(() => _isEditing = true);
                      }
                    },
              icon: Icon(_isEditing ? Icons.close_rounded : Icons.edit_outlined),
              color: const Color(0xFFD4A359).inTheme(context, LightColors.goldText),
            );
          },
        ),
        const SizedBox(width: 8),
      ],
    ),
    body: BlocConsumer<StaffProfileCubit, StaffProfileState>(
      listener: (context, state) => _syncProfile(state),
      builder: (context, state) {
        if (state.status == StaffProfileStatus.loading || state.status == StaffProfileStatus.initial) {
          return Center(child: CircularProgressIndicator(color: const Color(0xFFD4A359).inTheme(context, LightColors.goldText)));
        }
        if (state.profile == null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(context.tr(state.error ?? 'Could not load profile.'), textAlign: TextAlign.center, style: TextStyle(color: Colors.white70.inTheme(context, LightColors.secondaryText))),
            ),
          );
        }
        final saving = state.status == StaffProfileStatus.saving;
        return SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 18),
                    decoration: BoxDecoration(
                      color: const Color(0xFF17212B).inTheme(context, LightColors.surface),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: const Color(0xFF2B3947).inTheme(context, LightColors.border)),
                    ),
                    child: Center(
                      child: Column(
                        children: [
                          ProfileHeader(role: widget.role, photoUrl: _photoUrl, photoBytes: _pickedPhotoBytes),
                        if (_isEditing) ...[
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            onPressed: _isUploadingPhoto ? null : _pickProfilePhoto,
                            icon: _isUploadingPhoto
                                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Icon(Icons.photo_library_outlined),
                            label: Text(context.tr(_isUploadingPhoto ? 'Uploading photo...' : 'Choose photo from device')),
                            style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFD4A359).inTheme(context, LightColors.goldText), side: BorderSide(color: const Color(0xFFD4A359).inTheme(context, LightColors.goldText))),
                          ),
                        ],
                      ],
                    ),
                  ),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF17212B).inTheme(context, LightColors.surface),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFF2B3947).inTheme(context, LightColors.border)),
                    ),
                    child: Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        ProfileTextField(controller: _name, label: 'Full name', icon: Icons.person_outline, enabled: _isEditing, validator: (v) => v == null || v.trim().isEmpty ? context.tr('Name is required.') : null),
                        const SizedBox(height: 14),
                        ProfileTextField(controller: _phone, label: 'Phone number', icon: Icons.phone_outlined, keyboardType: TextInputType.phone, enabled: _isEditing),
                        const SizedBox(height: 14),
                        ProfileTextField(controller: _email, label: 'Email address', icon: Icons.email_outlined, readOnly: true, enabled: false, helperText: 'Email changes are managed through account security.'),
                      ],
                    ),
                  ),
                  ),
                  const SizedBox(height: 22),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: const Color(0xFF17212B).inTheme(context, LightColors.surface),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: const Color(0xFF2B3947).inTheme(context, LightColors.border)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Icon(Icons.tune_rounded, color: const Color(0xFFD4A359).inTheme(context, LightColors.goldText)),
                          const SizedBox(width: 10),
                          Text(context.tr('Settings'), style: TextStyle(color: Colors.white.inTheme(context, LightColors.text), fontSize: 17, fontWeight: FontWeight.w800)),
                        ]),
                        const SizedBox(height: 14),
                        Row(children: [
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(context.tr('App language'), style: TextStyle(color: Colors.white.inTheme(context, LightColors.text), fontWeight: FontWeight.w600)),
                            const SizedBox(height: 3),
                            Text(context.tr('Choose your preferred language'), style: TextStyle(color: const Color(0xFF9AA8B6).inTheme(context, LightColors.secondaryText), fontSize: 12)),
                          ])),
                          const LanguageToggle(),
                        ]),
                        const Divider(height: 26),
                        Row(children: [
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(context.tr('Appearance'), style: TextStyle(color: Colors.white.inTheme(context, LightColors.text), fontWeight: FontWeight.w600)),
                            const SizedBox(height: 3),
                            Text(context.tr('Change the app theme'), style: TextStyle(color: const Color(0xFF9AA8B6).inTheme(context, LightColors.secondaryText), fontSize: 12)),
                          ])),
                          const ThemeToggle(),
                        ]),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF17212B).inTheme(context, LightColors.surface),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFF2B3947).inTheme(context, LightColors.border)),
                    ),
                    child: ListTile(
                      onTap: _logout,
                      leading: const Icon(Icons.logout_rounded, color: Color(0xFFE57373)),
                      title: Text(
                        context.tr('Sign out'),
                        style: const TextStyle(color: Color(0xFFE57373), fontWeight: FontWeight.w700),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFFE57373)),
                    ),
                  ),
                  if (state.error != null) ...[
                    const SizedBox(height: 14),
                    Text(context.tr(state.error!), style: TextStyle(color: Colors.redAccent.inTheme(context, LightColors.error))),
                  ],
                  if (_isEditing) ...[
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: saving || _isUploadingPhoto ? null : () => _cancelEditing(state),
                            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52), foregroundColor: Colors.white70.inTheme(context, LightColors.secondaryText), side: BorderSide(color: const Color(0xFF405060).inTheme(context, LightColors.border))),
                            child: Text(context.tr('Cancel')),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            onPressed: saving || _isUploadingPhoto ? null : _save,
                            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFD4A359).inTheme(context, LightColors.gold), foregroundColor: Colors.black.inTheme(context, LightColors.onGold), minimumSize: const Size.fromHeight(52), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                            child: saving ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black)) : Text(context.tr('Save Changes'), style: const TextStyle(fontWeight: FontWeight.w700)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}
