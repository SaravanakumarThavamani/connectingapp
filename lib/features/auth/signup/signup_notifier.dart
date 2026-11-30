// ---------------- Notifier ----------------
import 'package:connectingapp/core/auth_repository.dart';
import 'package:connectingapp/features/auth/signup/signup_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class RegisterNotifier extends Notifier<RegisterState> {
  @override
  RegisterState build() => const RegisterState();

  void setName(String v) => state = state.copyWith(name: v);
  void setEmail(String v) => state = state.copyWith(email: v);
  void setPhone(String v) => state = state.copyWith(phone: v);
  void setPassword(String v) => state = state.copyWith(password: v);
  void setConfirm(String v) => state = state.copyWith(confirmPassword: v);
  void toggleObscure() => state = state.copyWith(obscure: !state.obscure);
  void toggleObscureConfirm() =>
      state = state.copyWith(obscureConfirm: !state.obscureConfirm);
  void toggleAgree(bool? v) => state = state.copyWith(agree: v ?? false);

  /// Returns true when registration succeeds.
  Future<bool> register() async {
    state = state.copyWith(clearErrors: true);

    String? nameErr, emailErr, phoneErr, passErr, confirmErr, agreeErr;

    if (state.name.trim().length < 2) nameErr = 'Enter your full name';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(state.email.trim())) {
      emailErr = 'Enter a valid email';
    }
    if (!RegExp(r'^\+?[0-9]{10,14}$').hasMatch(state.phone.trim())) {
      phoneErr = 'Enter a valid phone number';
    }
    if (state.password.length < 6) {
      passErr = 'Password must be at least 6 characters';
    }
    if (state.confirmPassword != state.password) {
      confirmErr = 'Passwords do not match';
    }
    if (!state.agree) agreeErr = 'Accept the terms to continue';

    final hasError = [
      nameErr,
      emailErr,
      phoneErr,
      passErr,
      confirmErr,
      agreeErr,
    ].any((e) => e != null);
    if (hasError) {
      state = state.copyWith(
        nameError: nameErr,
        emailError: emailErr,
        phoneError: phoneErr,
        passwordError: passErr,
        confirmError: confirmErr,
        agreeError: agreeErr,
      );
      return false;
    }

    state = state.copyWith(loading: true);
    try {
      await ref
          .read(authRepositoryProvider)
          .register(
            name: state.name,
            email: state.email,
            phone: state.phone,
            password: state.password,
          );
      state = state.copyWith(loading: false);
      return true;
    } catch (e) {
      state = state.copyWith(loading: false, error: AuthRepository.message(e));
      return false;
    }
  }
}
