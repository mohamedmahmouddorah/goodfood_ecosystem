import '../../domain/entities/staff_profile.dart';
import '../../domain/repositories/staff_profile_repository.dart';
import '../data_sources/staff_profile_remote_data_source.dart';

class StaffProfileRepositoryImpl implements StaffProfileRepository {
  StaffProfileRepositoryImpl(this._remote);
  final StaffProfileRemoteDataSource _remote;

  @override
  Future<StaffProfile> getProfile(String expectedRole) =>
      _remote.getProfile(expectedRole);

  @override
  Future<void> updateProfile({
    required String name,
    required String phone,
    required String photoUrl,
    required String expectedRole,
  }) => _remote.updateProfile(
        name: name,
        phone: phone,
        photoUrl: photoUrl,
        expectedRole: expectedRole,
      );
}
