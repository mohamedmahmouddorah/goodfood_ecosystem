import '../../domain/entities/staff_profile.dart';

enum StaffProfileStatus { initial, loading, loaded, saving, saved, failure }

class StaffProfileState {
  const StaffProfileState({
    this.status = StaffProfileStatus.initial,
    this.profile,
    this.error,
  });
  final StaffProfileStatus status;
  final StaffProfile? profile;
  final String? error;

  StaffProfileState copyWith({
    StaffProfileStatus? status,
    StaffProfile? profile,
    String? error,
    bool clearError = false,
  }) => StaffProfileState(
    status: status ?? this.status,
    profile: profile ?? this.profile,
    error: clearError ? null : error ?? this.error,
  );
}
