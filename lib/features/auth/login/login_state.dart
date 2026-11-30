class LoginState {
  final String email;
  final String password;
  final bool obscure;
  final bool remember;
  final bool loading;
  final String? emailError;
  final String? passwordError;
  final String? error; // server / network error

  const LoginState({
    this.email = '',
    this.password = '',
    this.obscure = true,
    this.remember = false,
    this.loading = false,
    this.emailError,
    this.passwordError,
    this.error,
  });

  LoginState copyWith({
    String? email,
    String? password,
    bool? obscure,
    bool? remember,
    bool? loading,
    String? emailError,
    String? passwordError,
    String? error,
    bool clearErrors = false,
  }) {
    return LoginState(
      email: email ?? this.email,
      password: password ?? this.password,
      obscure: obscure ?? this.obscure,
      remember: remember ?? this.remember,
      loading: loading ?? this.loading,
      emailError: clearErrors ? null : (emailError ?? this.emailError),
      passwordError: clearErrors ? null : (passwordError ?? this.passwordError),
      error: clearErrors ? null : (error ?? this.error),
    );
  }
}
