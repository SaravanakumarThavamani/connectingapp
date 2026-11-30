// ---------------- State ----------------
class RegisterState {
  final String name;
  final String email;
  final String phone;
  final String password;
  final String confirmPassword;
  final bool obscure;
  final bool obscureConfirm;
  final bool agree;
  final bool loading;
  final String? nameError;
  final String? emailError;
  final String? phoneError;
  final String? passwordError;
  final String? confirmError;
  final String? agreeError;
  final String? error; // server / network error

  const RegisterState({
    this.name = '',
    this.email = '',
    this.phone = '',
    this.password = '',
    this.confirmPassword = '',
    this.obscure = true,
    this.obscureConfirm = true,
    this.agree = false,
    this.loading = false,
    this.nameError,
    this.emailError,
    this.phoneError,
    this.passwordError,
    this.confirmError,
    this.agreeError,
    this.error,
  });

  RegisterState copyWith({
    String? name,
    String? email,
    String? phone,
    String? password,
    String? confirmPassword,
    bool? obscure,
    bool? obscureConfirm,
    bool? agree,
    bool? loading,
    String? nameError,
    String? emailError,
    String? phoneError,
    String? passwordError,
    String? confirmError,
    String? agreeError,
    String? error,
    bool clearErrors = false,
  }) {
    return RegisterState(
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      password: password ?? this.password,
      confirmPassword: confirmPassword ?? this.confirmPassword,
      obscure: obscure ?? this.obscure,
      obscureConfirm: obscureConfirm ?? this.obscureConfirm,
      agree: agree ?? this.agree,
      loading: loading ?? this.loading,
      nameError: clearErrors ? null : (nameError ?? this.nameError),
      emailError: clearErrors ? null : (emailError ?? this.emailError),
      phoneError: clearErrors ? null : (phoneError ?? this.phoneError),
      passwordError: clearErrors ? null : (passwordError ?? this.passwordError),
      confirmError: clearErrors ? null : (confirmError ?? this.confirmError),
      agreeError: clearErrors ? null : (agreeError ?? this.agreeError),
      error: clearErrors ? null : (error ?? this.error),
    );
  }
}
