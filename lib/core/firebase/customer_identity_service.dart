import 'package:firebase_auth/firebase_auth.dart';

/// Provides a stable, anonymous Firebase identity for the guest customer.
/// This is not a customer profile or a login flow; Firebase keeps the UID
/// for the lifetime of the anonymous Auth session.
class CustomerIdentityService {
  CustomerIdentityService(this.auth);

  final FirebaseAuth auth;
  Future<User>? _pending;

  Future<User> ensureSignedIn() => _pending ??= _ensureAnonymous()
      .whenComplete(() => _pending = null);

  /// Returns the already-authenticated guest without silently creating or
  /// replacing an identity. Use this for operations on an existing order.
  Future<User> requireCurrentGuest() async {
    final restored = await auth.authStateChanges().first;
    final user = auth.currentUser ?? restored;
    if (user == null || !user.isAnonymous) {
      throw StateError(
        'The original customer session is no longer active. '
        'Reopen this order from the same customer session.',
      );
    }
    return user;
  }

  Future<User> _ensureAnonymous() async {
    // Wait until Firebase has restored the persisted session.
    final restored = await auth.authStateChanges().first;
    final current = auth.currentUser ?? restored;

    // Never use a staff/admin UID as the owner of a guest order.
    if (current != null && current.isAnonymous) return current;

    // Customer and staff roles share this Firebase app. Switch to a guest
    // identity before entering the customer order flow so ownership checks
    // never accidentally bind an order to a staff account.
    if (current != null) await auth.signOut();

    final credential = await auth.signInAnonymously();
    final user = credential.user;
    if (user == null || !user.isAnonymous) {
      throw StateError('Could not establish a guest customer identity.');
    }
    return user;
  }
}
