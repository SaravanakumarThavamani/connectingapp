import 'package:connectingapp/core/auth_repository.dart';
import 'package:connectingapp/features/auth/login/login_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class LoginNotifier extends Notifier<LoginState> {
  @override
  LoginState build() => const LoginState();

  void setEmail(String v) => state = state.copyWith(email: v);
  void setPassword(String v) => state = state.copyWith(password: v);
  void toggleObscure() => state = state.copyWith(obscure: !state.obscure);
  void toggleRemember(bool? v) => state = state.copyWith(remember: v ?? false);

  /// Returns true when login succeeds.
  Future<bool> login() async {
    state = state.copyWith(clearErrors: true);

    String? emailErr;
    String? passErr;
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(state.email.trim())) {
      emailErr = 'Enter a valid email';
    }
    if (state.password.length < 6) {
      passErr = 'Password must be at least 6 characters';
    }
    if (emailErr != null || passErr != null) {
      state = state.copyWith(emailError: emailErr, passwordError: passErr);
      return false;
    }

    state = state.copyWith(loading: true);
    try {
      await ref
          .read(authRepositoryProvider)
          .signIn(state.email, state.password);
      state = state.copyWith(loading: false);
      return true;
    } catch (e) {
      state = state.copyWith(loading: false, error: AuthRepository.message(e));
      return false;
    }
  }

  /// Returns true when Google sign-in succeeds (false if cancelled/failed).
  Future<bool> google() async {
    state = state.copyWith(clearErrors: true, loading: true);
    try {
      final ok = await ref.read(authRepositoryProvider).signInWithGoogle();
      state = state.copyWith(loading: false);
      return ok;
    } catch (e) {
      state = state.copyWith(loading: false, error: AuthRepository.message(e));
      return false;
    }
  }

  /// Returns an error message, or null when the reset email was sent.
  Future<String?> resetPassword(String email) async {
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim())) {
      return 'Enter a valid email';
    }
    try {
      await ref.read(authRepositoryProvider).sendPasswordReset(email);
      return null;
    } catch (e) {
      return AuthRepository.message(e);
    }
  }
}
