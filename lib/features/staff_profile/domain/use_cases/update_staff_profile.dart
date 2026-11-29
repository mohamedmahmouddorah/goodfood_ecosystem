import '../repositories/staff_profile_repository.dart';

class UpdateStaffProfile {
  const UpdateStaffProfile(this._repository);
  final StaffProfileRepository _repository;
  Future<void> call({
    required String name,
    required String phone,
    required String photoUrl,
    required String role,
  }) => _repository.updateProfile(
        name: name,
        phone: phone,
        photoUrl: photoUrl,
        expectedRole: role,
      );
}
