import '../../domain/entities/staff_profile.dart';

class StaffProfileModel extends StaffProfile {
  const StaffProfileModel({
    required super.uid,
    required super.name,
    required super.phone,
    required super.photoUrl,
    required super.email,
    required super.role,
  });

  factory StaffProfileModel.fromMap(
    String uid,
    Map<String, dynamic> data,
    String authEmail,
  ) => StaffProfileModel(
    uid: uid,
    name: (data['name'] ?? '').toString(),
    phone: (data['phone'] ?? '').toString(),
    photoUrl: (data['img_url'] ?? '').toString(),
    email: authEmail.isNotEmpty ? authEmail : (data['email'] ?? '').toString(),
    role: (data['role'] ?? '').toString(),
  );
}
