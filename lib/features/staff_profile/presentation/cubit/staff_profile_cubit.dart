import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/use_cases/get_staff_profile.dart';
import '../../domain/use_cases/update_staff_profile.dart';
import 'staff_profile_state.dart';

class StaffProfileCubit extends Cubit<StaffProfileState> {
  StaffProfileCubit({required GetStaffProfile getProfile, required UpdateStaffProfile updateProfile})
      : _getProfile = getProfile,
        _updateProfile = updateProfile,
        super(const StaffProfileState());

  final GetStaffProfile _getProfile;
  final UpdateStaffProfile _updateProfile;

  Future<void> load(String role) async {
    emit(state.copyWith(status: StaffProfileStatus.loading, clearError: true));
    try {
      final profile = await _getProfile(role);
      emit(state.copyWith(status: StaffProfileStatus.loaded, profile: profile, clearError: true));
    } catch (e) {
      emit(state.copyWith(status: StaffProfileStatus.failure, error: e.toString()));
    }
  }

  Future<bool> save({required String role, required String name, required String phone, required String photoUrl}) async {
    if (state.status == StaffProfileStatus.saving) return false;
    emit(state.copyWith(status: StaffProfileStatus.saving, clearError: true));
    try {
      await _updateProfile(name: name, phone: phone, photoUrl: photoUrl, role: role);
      await load(role);
      return state.status == StaffProfileStatus.loaded;
    } catch (e) {
      emit(state.copyWith(status: StaffProfileStatus.failure, error: e.toString()));
      return false;
    }
  }
}
