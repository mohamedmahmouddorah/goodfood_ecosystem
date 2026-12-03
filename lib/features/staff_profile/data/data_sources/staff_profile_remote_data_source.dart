import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../core/firebase/firebase_environment.dart';
import '../models/staff_profile_model.dart';

class StaffProfileRemoteDataSource {
  final FirebaseFirestore _store = FirebaseEnvironment.store;

  Future<StaffProfileModel> getProfile(String expectedRole) async {
    final user = FirebaseEnvironment.auth.currentUser;
    if (user == null) throw StateError('You are not signed in.');
    final snapshot = await _store.collection('users').doc(user.uid).get();
    if (!snapshot.exists) throw StateError('Profile was not found.');
    final data = snapshot.data()!;
    final role = (data['role'] ?? '').toString();
    if (role.toLowerCase() != expectedRole.toLowerCase()) {
      throw StateError('This profile does not belong to this account role.');
    }
    return StaffProfileModel.fromMap(user.uid, data, user.email ?? '');
  }

  Future<void> updateProfile({
    required String name,
    required String phone,
    required String photoUrl,
    required String expectedRole,
  }) async {
    final user = FirebaseEnvironment.auth.currentUser;
    if (user == null) throw StateError('You are not signed in.');
    final ref = _store.collection('users').doc(user.uid);
    final snapshot = await ref.get();
    if (!snapshot.exists) throw StateError('Profile was not found.');
    final role = (snapshot.data()?['role'] ?? '').toString();
    if (role.toLowerCase() != expectedRole.toLowerCase()) {
      throw StateError('This profile does not belong to this account role.');
    }
    await ref.update({
      'name': name.trim(),
      'phone': phone.trim(),
      'img_url': photoUrl.trim().isEmpty ? FieldValue.delete() : photoUrl.trim(),
    });
  }
}
