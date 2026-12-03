import 'package:connectingapp/core/providers.dart';
import 'package:connectingapp/core/push_service.dart';
import 'package:connectingapp/core/session_store.dart';
import 'package:connectingapp/core/user_repository.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthRepository {
  AuthRepository(this._auth, this._users, [this._push]);
  final FirebaseAuth _auth;
  final UserRepository _users;
  final PushService? _push;

  User? get currentUser => _auth.currentUser;

  Future<void> signIn(
    String email,
    String password, {
    bool remember = true,
  }) async {
    final cred = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    await SessionStore.saveEmailLogin(
      remember: remember,
      email: email,
      password: password,
    );
    await _users.ensureProfile(cred.user!);
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = cred.user!;
    await SessionStore.markKeepSignedIn();
    await user.updateDisplayName(name.trim());
    await _users.ensureProfile(user, name: name.trim());
  }

  /// Returns false when the user cancelled the Google picker.
  Future<bool> signInWithGoogle() async {
    try {
      _googleInit ??= GoogleSignIn.instance.initialize(
        // Only needed if google-services.json has no web client yet.
        serverClientId: kGoogleServerClientId.isEmpty
            ? null
            : kGoogleServerClientId,
      );
      await _googleInit;
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw StateError('google-no-id-token');
      }
      return await _finishGoogle(GoogleAuthProvider.credential(idToken: idToken));
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return false;
      rethrow;
    }
  }

  /// Web client ID (Firebase console -> Authentication -> Sign-in method ->
  /// Google -> Web SDK configuration). Leave empty when the re-downloaded
  /// google-services.json already contains an oauth_client list.
  static const String kGoogleServerClientId = '';

  static Future<void>? _googleInit;

  Future<bool> _finishGoogle(AuthCredential cred) async {
    final result = await _auth.signInWithCredential(cred);
    await SessionStore.markKeepSignedIn();
    await _users.ensureProfile(result.user!);
    return true;
  }

  /// Changes the password of the signed-in email/password account. Firebase
  /// requires the current password again (re-authentication) first.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null || email == null || email.isEmpty) {
      throw StateError('no-password-account');
    }
    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: email, password: currentPassword),
    );
    await user.updatePassword(newPassword);
    await SessionStore.updateSavedPassword(newPassword);
  }

  Future<void> sendPasswordReset(String email) =>
      _auth.sendPasswordResetEmail(email: email.trim());

  // ---------- Phone OTP ----------
  Future<void> verifyPhone({
    required String phone,
    required void Function(String verificationId) onCodeSent,
    required void Function(String message) onError,
    required void Function() onAutoSignedIn,
  }) {
    return _auth.verifyPhoneNumber(
      phoneNumber: phone,
      timeout: const Duration(seconds: 60),
      verificationCompleted: (cred) async {
        // Android instant verification / auto-retrieval.
        try {
          final r = await _auth.signInWithCredential(cred);
          await SessionStore.markKeepSignedIn();
          await _users.ensureProfile(r.user!);
          onAutoSignedIn();
        } catch (e) {
          onError(message(e));
        }
      },
      verificationFailed: (e) => onError(message(e)),
      codeSent: (id, _) => onCodeSent(id),
      codeAutoRetrievalTimeout: (_) {},
    );
  }

  Future<void> confirmOtp({
    required String verificationId,
    required String code,
    required String phone,
  }) async {
    final cred = PhoneAuthProvider.credential(
      verificationId: verificationId,
      smsCode: code.trim(),
    );
    final result = await _auth.signInWithCredential(cred);
    await SessionStore.markKeepSignedIn();
    await _users.ensureProfile(result.user!);
  }

  Future<void> signOut() async {
    final uid = _auth.currentUser?.uid;
    if (uid != null) {
      try {
        await _push?.stop(uid); // stop pushes to this phone
      } catch (_) {}
      try {
        await _users.setOnline(uid, false);
      } catch (_) {}
    }
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
    await _auth.signOut();
  }

  /// Human readable message for any auth error.
  static String message(Object e) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'invalid-email':
          return 'That email address is not valid.';
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          return 'Incorrect email or password.';
        case 'user-disabled':
          return 'This account has been disabled.';
        case 'email-already-in-use':
          return 'An account already exists for that email.';
        case 'weak-password':
          return 'Password is too weak.';
        case 'too-many-requests':
          return 'Too many attempts. Try again later.';
        case 'network-request-failed':
          return 'No internet connection.';
        case 'invalid-phone-number':
          return 'Enter the phone number with country code, e.g. +91…';
        case 'invalid-verification-code':
          return 'The OTP you entered is wrong.';
        case 'session-expired':
          return 'The OTP expired. Request a new one.';
        case 'account-exists-with-different-credential':
          return 'An account exists with a different sign-in method.';
        default:
          return e.message ?? 'Authentication failed (${e.code}).';
      }
    }
    if (e is GoogleSignInException) {
      switch (e.code) {
        case GoogleSignInExceptionCode.clientConfigurationError:
        case GoogleSignInExceptionCode.providerConfigurationError:
          return 'Google sign-in is not set up for this build. Add the '
              'SHA-1 and SHA-256 in Firebase and download google-services.json again.';
        case GoogleSignInExceptionCode.uiUnavailable:
          return 'Google sign-in is unavailable right now. Try again.';
        default:
          return 'Google sign-in failed. Please try again.';
      }
    }
    if (e is StateError && e.message == 'google-no-id-token') {
      return 'Google did not return a token. Re-download google-services.json '
          'after adding your SHA-1 in Firebase.';
    }
    return 'Something went wrong. Please try again.';
  }
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(
    ref.watch(firebaseAuthProvider),
    ref.watch(userRepositoryProvider),
    ref.watch(pushServiceProvider),
  ),
);
