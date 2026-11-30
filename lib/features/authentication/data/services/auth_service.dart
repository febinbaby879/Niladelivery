import 'package:firebase_auth/firebase_auth.dart';
import '../../../../core/constants/app_constants.dart';

class AuthService {
  AuthService({FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  bool isAuthorizedAdmin(User? user) {
    if (user == null) return false;
    const configured = AppConstants.configuredAdminEmail;
    if (configured.isEmpty) return true;
    return (user.email ?? '').toLowerCase() == configured.toLowerCase();
  }

  Future<UserCredential> signInWithEmailPassword({
    required String email,
    required String password,
  }) async {
    final trimmedEmail = email.trim();
    const configured = AppConstants.configuredAdminEmail;
    if (configured.isNotEmpty &&
        trimmedEmail.toLowerCase() != configured.toLowerCase()) {
      throw FirebaseAuthException(
        code: 'unauthorized-admin',
        message: 'Only the authorized Nila Home Care admin can sign in.',
      );
    }

    final credential = await _auth.signInWithEmailAndPassword(
      email: trimmedEmail,
      password: password,
    );

    if (!isAuthorizedAdmin(credential.user)) {
      await _auth.signOut();
      throw FirebaseAuthException(
        code: 'unauthorized-admin',
        message: 'Only the authorized Nila Home Care admin can sign in.',
      );
    }
    return credential;
  }

  Future<void> sendPasswordReset(String email) {
    return _auth.sendPasswordResetEmail(email: email.trim());
  }

  Future<void> signOut() => _auth.signOut();
}
