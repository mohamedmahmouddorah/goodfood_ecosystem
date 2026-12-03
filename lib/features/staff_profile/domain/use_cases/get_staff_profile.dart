import '../entities/staff_profile.dart';
import '../repositories/staff_profile_repository.dart';

class GetStaffProfile {
  const GetStaffProfile(this._repository);
  final StaffProfileRepository _repository;
  Future<StaffProfile> call(String role) => _repository.getProfile(role);
}
