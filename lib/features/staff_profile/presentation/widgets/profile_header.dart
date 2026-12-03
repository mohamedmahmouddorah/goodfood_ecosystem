import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../../../core/theme/light_colors.dart';
import '../../../../core/localization/goodfood_localizations.dart';

class ProfileHeader extends StatelessWidget {
  const ProfileHeader({super.key, required this.role, required this.photoUrl, this.photoBytes});
  final String role;
  final String photoUrl;
  final Uint8List? photoBytes;

  @override
  Widget build(BuildContext context) {
    final hasPhoto = photoUrl.trim().startsWith('http');
    return Column(children: [
      CircleAvatar(
        radius: 42,
        backgroundColor: const Color(0xFF253342).inTheme(context, LightColors.secondarySurface),
        backgroundImage: photoBytes == null && hasPhoto ? NetworkImage(photoUrl.trim()) : null,
        foregroundImage: photoBytes == null ? null : MemoryImage(photoBytes!),
        child: photoBytes != null || hasPhoto ? null : Icon(Icons.person, size: 42, color: const Color(0xFFD4A359).inTheme(context, LightColors.goldText)),
      ),
      const SizedBox(height: 12),
      Text(context.tr(role == 'Chef' ? 'Chef' : role), textAlign: TextAlign.center, style: TextStyle(color: const Color(0xFFD4A359).inTheme(context, LightColors.goldText), fontSize: 13, letterSpacing: 1.2, fontWeight: FontWeight.w700)),
    ]);
  }
}
