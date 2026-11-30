import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import '../../../../core/utils/app_logger.dart';
import '../../data/services/auth_service.dart';

class AuthController extends GetxController {
  AuthController({
    AuthService? authService,
    bool autoListen = true,
  })  : _authService = authService,
        _autoListen = autoListen;

  final AuthService? _authService;
  final bool _autoListen;

  AuthService get _service => _authService ?? AuthService();

  final Rxn<User> currentUser = Rxn<User>();
  final isAuthenticated = false.obs;
  final isInitializing = true.obs;
  final isSigningIn = false.obs;
  final errorMessage = RxnString();
  final adminEmail = ''.obs;
  final adminUid = ''.obs;

  StreamSubscription<User?>? _authSub;

  @override
  void onInit() {
    super.onInit();
    if (!_autoListen) {
      isInitializing.value = false;
      return;
    }
    final initial = _service.currentUser;
    _applyUser(initial);
    isInitializing.value = false;
    _authSub = _service.authStateChanges.listen(
      (user) {
        _applyUser(user);
        isInitializing.value = false;
      },
      onError: (Object error, StackTrace st) {
        AppLogger.error('AuthStream', error, st);
        errorMessage.value = error.toString();
        isInitializing.value = false;
      },
    );
  }

  void _applyUser(User? user) {
    if (user != null && !_service.isAuthorizedAdmin(user)) {
      AppLogger.error(
        'Auth',
        'Unauthorized account attempted access: ${user.email ?? user.uid}',
      );
      _service.signOut();
      currentUser.value = null;
      isAuthenticated.value = false;
      adminEmail.value = '';
      adminUid.value = '';
      errorMessage.value =
          'This account is not authorized for Nila Home Care admin access.';
      return;
    }
    currentUser.value = user;
    isAuthenticated.value = user != null;
    adminEmail.value = user?.email ?? '';
    adminUid.value = user?.uid ?? '';
    if (user != null) {
      AppLogger.info('Auth', 'Signed in as ${user.email} (${user.uid})');
    }
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    errorMessage.value = null;
    isSigningIn.value = true;
    try {
      await _service.signInWithEmailPassword(
        email: email,
        password: password,
      );
      return true;
    } on FirebaseAuthException catch (e, st) {
      AppLogger.error('AuthLogin', e, st);
      errorMessage.value = _mapAuthError(e);
      return false;
    } catch (e, st) {
      AppLogger.error('AuthLogin', e, st);
      errorMessage.value = 'Login failed: $e';
      return false;
    } finally {
      isSigningIn.value = false;
    }
  }

  Future<void> sendPasswordReset(String email) async {
    errorMessage.value = null;
    try {
      await _service.sendPasswordReset(email);
      Get.snackbar(
        'Reset link sent',
        'Check your email inbox for password reset instructions.',
      );
    } on FirebaseAuthException catch (e, st) {
      AppLogger.error('AuthReset', e, st);
      errorMessage.value = _mapAuthError(e);
    } catch (e, st) {
      AppLogger.error('AuthReset', e, st);
      errorMessage.value = e.toString();
    }
  }

  Future<void> logout() async {
    errorMessage.value = null;
    try {
      await _service.signOut();
      AppLogger.info('Auth', 'Signed out');
    } catch (e, st) {
      AppLogger.error('AuthLogout', e, st);
    }
  }

  String _mapAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'Enter a valid admin email address.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Invalid email or password.';
      case 'user-disabled':
        return 'This admin account has been disabled.';
      case 'too-many-requests':
        return 'Too many login attempts. Please wait and try again.';
      case 'operation-not-allowed':
        return 'Email/Password sign-in is not enabled in Firebase Authentication.';
      case 'unauthorized-admin':
        return e.message ?? 'Unauthorized account.';
      default:
        return e.message ?? 'Authentication failed (${e.code}).';
    }
  }

  @override
  void onClose() {
    _authSub?.cancel();
    super.onClose();
  }
}
