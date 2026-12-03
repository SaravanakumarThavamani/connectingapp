import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the login screen should show when it opens.
class RememberedLogin {
  final bool remember;
  final String email;
  final String password;
  const RememberedLogin({
    required this.remember,
    required this.email,
    this.password = '',
  });
}

/// Stores the "Remember me" choice.
///
/// - Remember me ON  -> the session is kept across app restarts and the email
///   is pre-filled on the login screen.
/// - Remember me OFF -> the user is signed out the next time the app starts and
///   the email is forgotten.
///
/// When Remember me is ticked the password is also kept, encrypted with the
/// Android Keystore / iOS Keychain (flutter_secure_storage), and removed when
/// it is unticked.
class SessionStore {
  static const _kKeep = 'keep_signed_in';
  static const _kEmail = 'remembered_email';
  static const _kPass = 'remembered_password';
  static const _secure = FlutterSecureStorage();

  /// Defaults to true so existing users and Google/phone sign-ins stay signed in.
  static Future<bool> keepSignedIn() async {
    final p = await SharedPreferences.getInstance();
    return p.getBool(_kKeep) ?? true;
  }

  static Future<RememberedLogin> load() async {
    final p = await SharedPreferences.getInstance();
    final remember = p.getBool(_kKeep) ?? true;
    var password = '';
    if (remember) {
      try {
        password = await _secure.read(key: _kPass) ?? '';
      } catch (_) {}
    }
    return RememberedLogin(
      remember: remember,
      email: p.getString(_kEmail) ?? '',
      password: password,
    );
  }

  /// Called after a successful email + password sign-in.
  static Future<void> saveEmailLogin({
    required bool remember,
    required String email,
    required String password,
  }) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kKeep, remember);
    if (remember) {
      await p.setString(_kEmail, email.trim());
      try {
        await _secure.write(key: _kPass, value: password);
      } catch (_) {}
    } else {
      await p.remove(_kEmail);
      try {
        await _secure.delete(key: _kPass);
      } catch (_) {}
    }
  }

  /// After the user changes their password in the app: keep the saved copy
  /// in step, but only when one was saved.
  static Future<void> updateSavedPassword(String newPassword) async {
    try {
      if (await _secure.read(key: _kPass) != null) {
        await _secure.write(key: _kPass, value: newPassword);
      }
    } catch (_) {}
  }

  /// Google and phone sign-ins have no checkbox: always stay signed in.
  static Future<void> markKeepSignedIn() async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kKeep, true);
  }
}
