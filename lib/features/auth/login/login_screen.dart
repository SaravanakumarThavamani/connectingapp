import 'package:connectingapp/const/app_button.dart';
import 'package:connectingapp/const/auth_layout.dart';
import 'package:connectingapp/const/color_constant.dart';
import 'package:connectingapp/const/common_text_widget.dart';
import 'package:connectingapp/const/size_constant.dart';
import 'package:connectingapp/features/auth/login/login_notifier.dart';
import 'package:connectingapp/features/auth/login/login_state.dart';
import 'package:connectingapp/features/auth/forgot/forgot_password_screen.dart';
import 'package:connectingapp/features/auth/signup/signup_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final loginProvider = NotifierProvider<LoginNotifier, LoginState>(
  LoginNotifier.new,
);

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    // One email controller for the whole sign-in flow: the Forgot password
    // screen uses this same controller, and the login state follows it.
    _emailCtrl.addListener(_syncEmail);
    // Pre-fill the email and checkbox saved by "Remember me".
    ref.read(loginProvider.notifier).restore().then((saved) {
      if (!mounted) return;
      if (_emailCtrl.text.isEmpty) _emailCtrl.text = saved.email;
      if (_passCtrl.text.isEmpty) _passCtrl.text = saved.password;
    });
  }

  void _syncEmail() {
    final text = _emailCtrl.text;
    if (ref.read(loginProvider).email != text) {
      ref.read(loginProvider.notifier).setEmail(text);
    }
  }

  @override
  void dispose() {
    _emailCtrl.removeListener(_syncEmail);
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(loginProvider);
    final n = ref.read(loginProvider.notifier);

    return AuthScaffold(
      title: 'Welcome back',
      subtitle: 'Sign in to chat and call your friends.',
      footer: const _SignupRow(),
      children: [
        AppTextFormField(
          controller: _emailCtrl,
          label: 'Email',
          hint: 'you@example.com',
          prefixIconData: Icons.email_outlined,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          errorText: s.emailError,
        ),
        SizedBox(height: context.sh(14)),
        AppTextFormField(
          controller: _passCtrl,
          label: 'Password',
          hint: '••••••',
          prefixIconData: Icons.lock_outline,
          obscureText: s.obscure,
          suffixIcon: IconButton(
            icon: Icon(
              s.obscure
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              size: 20,
            ),
            onPressed: n.toggleObscure,
          ),
          textInputAction: TextInputAction.done,
          errorText: s.passwordError,
          onChanged: n.setPassword,
          onSubmitted: (_) => _submit(),
        ),
        SizedBox(height: context.sh(6)),
        Row(
          children: [
            SizedBox(
              width: context.sw(24),
              height: context.sw(24),
              child: Checkbox(
                value: s.remember,
                onChanged: n.toggleRemember,
                activeColor: AppColors.primary,
              ),
            ),
            SizedBox(width: context.sw(8)),
            const AppText('Remember me', size: 12, color: AppColors.text),
            const Spacer(),
            TextButton(
              onPressed: _forgot,
              child: const AppText(
                'Forgot password?',
                size: 12,
                weight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
          ],
        ),
        SizedBox(height: context.sh(10)),
        AppButton(
          label: 'Sign in',
          loading: s.loading,
          onPressed: _submit,
        ),
        SizedBox(height: context.sh(20)),
        Row(
          children: [
            const Expanded(child: Divider()),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: context.sw(10)),
              child: const AppText(
                'or continue with',
                size: 12,
                color: AppColors.hint,
              ),
            ),
            const Expanded(child: Divider()),
          ],
        ),
        SizedBox(height: context.sh(16)),
        _GoogleButton(onTap: s.loading ? null : _google),
      ],
    );
  }

  void _showError(String? msg) {
    if (msg == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  /// After a successful sign-in the AuthGate swaps the root to the home
  /// screen; pop anything pushed on top and clear stale credentials.
  void _done() {
    ref.invalidate(loginProvider);
    if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  Future<void> _submit() async {
    final ok = await ref.read(loginProvider.notifier).login();
    if (!mounted) return;
    if (ok) {
      _done();
    } else {
      _showError(ref.read(loginProvider).error);
    }
  }

  Future<void> _google() async {
    final ok = await ref.read(loginProvider.notifier).google();
    if (!mounted) return;
    if (ok) {
      _done();
    } else {
      _showError(
        ref.read(loginProvider).error ??
            'Google sign-in was cancelled. If you did not cancel it, the app '
                'still needs its SHA-1 added in Firebase (see SETUP).',
      );
    }
  }

  void _forgot() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ForgotPasswordScreen(emailController: _emailCtrl),
      ),
    );
  }
}

class _GoogleButton extends StatelessWidget {
  final VoidCallback? onTap;
  const _GoogleButton({this.onTap});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: context.sh(52),
      child: OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(
          Icons.g_mobiledata_rounded,
          size: context.sw(30),
          color: const Color(0xFF4285F4),
        ),
        label: const AppText(
          'Continue with Google',
          size: 14,
          weight: FontWeight.w600,
          color: AppColors.text,
        ),
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(context.sw(16)),
          ),
        ),
      ),
    );
  }
}

class _SignupRow extends StatelessWidget {
  const _SignupRow();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: context.sh(24)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const AppText(
            'New to ChatCall?',
            size: 13,
            color: AppColors.textSecondary,
          ),
          TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const RegisterScreen()),
            ),
            child: const AppText(
              'Create one',
              size: 13,
              weight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}
