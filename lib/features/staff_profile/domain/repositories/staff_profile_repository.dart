import '../entities/staff_profile.dart';

abstract class StaffProfileRepository {
  Future<StaffProfile> getProfile(String expectedRole);
  Future<void> updateProfile({
    required String name,
    required String phone,
    required String photoUrl,
    required String expectedRole,
  });
}
