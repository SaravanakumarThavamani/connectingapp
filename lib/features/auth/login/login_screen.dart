import 'package:connectingapp/const/color_constant.dart';
import 'package:connectingapp/const/common_text_widget.dart';
import 'package:connectingapp/const/size_constant.dart';
import 'package:connectingapp/features/auth/login/login_notifier.dart';
import 'package:connectingapp/features/auth/login/login_state.dart';
import 'package:connectingapp/features/auth/prompt_dialog.dart';
import 'package:connectingapp/features/auth/signup/signup_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final loginProvider = NotifierProvider<LoginNotifier, LoginState>(
  LoginNotifier.new,
);

class LoginScreen extends ConsumerWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SingleChildScrollView(
        child: Column(
          children: [
            _Header(),
            const _FormCard(),
            SizedBox(height: context.sh(8)),
            const _SignupRow(),
            SizedBox(height: context.sh(24)),
          ],
        ),
      ),
    );
  }
}

// ---------------- Header ----------------
class _Header extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: EdgeInsets.only(bottom: context.sh(24)),
      padding: EdgeInsets.fromLTRB(
        context.sw(24),
        MediaQuery.paddingOf(context).top + context.sh(36),
        context.sw(24),
        context.sh(36),
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primaryDark, AppColors.primary],
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(32),
          bottomRight: Radius.circular(32),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: context.sw(46),
                height: context.sw(46),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(context.sw(14)),
                ),
                child: Icon(
                  Icons.forum_rounded,
                  size: context.sw(25),
                  color: Colors.white,
                ),
              ),
              SizedBox(width: context.sw(12)),
              const AppText(
                'ChatCall',
                size: 20,
                weight: FontWeight.w700,
                color: Colors.white,
                letterSpacing: -0.3,
              ),
            ],
          ),
          SizedBox(height: context.sh(32)),
          const AppText(
            'Welcome back',
            size: 30,
            weight: FontWeight.w700,
            color: Colors.white,
            letterSpacing: -0.8,
          ),
          SizedBox(height: context.sh(8)),
          const AppText(
            'Sign in to chat and call your friends.',
            size: 15,
            color: Colors.white70,
            height: 1.4,
          ),
        ],
      ),
    );
  }
}

// ---------------- Form card ----------------
class _FormCard extends ConsumerWidget {
  const _FormCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(loginProvider);
    final n = ref.read(loginProvider.notifier);

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: context.sw(24)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Email
          AppTextFormField(
            label: 'Email',
            fillColor: AppColors.surface,
            borderColor: AppColors.outline,
            hint: 'you@example.com',
            prefixIconData: Icons.email_outlined,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            errorText: s.emailError,
            onChanged: n.setEmail,
          ),
          SizedBox(height: context.sh(14)),

          // Password
          AppTextFormField(
            label: 'Password',
            fillColor: AppColors.surface,
            borderColor: AppColors.outline,
            hint: '••••••',
            prefixIconData: Icons.lock_outline,
            obscureText: s.obscure,
            suffixIcon: IconButton(
              icon: Icon(
                s.obscure ? Icons.visibility_off : Icons.visibility,
                size: 20,
              ),
              onPressed: n.toggleObscure,
            ),
            textInputAction: TextInputAction.done,
            errorText: s.passwordError,
            onChanged: n.setPassword,
            onSubmitted: (_) => _submit(context, ref),
          ),
          SizedBox(height: context.sh(8)),

          // Remember + forgot
          Row(
            children: [
              SizedBox(
                width: context.sw(24),
                height: context.sw(24),
                child: Checkbox(
                  value: s.remember,
                  onChanged: n.toggleRemember,
                  activeColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
              SizedBox(width: context.sw(8)),
              const AppText('Remember me', size: 12, color: AppColors.text),
              const Spacer(),
              TextButton(
                onPressed: () => _forgot(context, ref),
                child: const AppText(
                  'Forgot password?',
                  size: 12,
                  weight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          SizedBox(height: context.sh(12)),

          // Login button
          SizedBox(
            width: double.infinity,
            height: context.sh(52),
            child: ElevatedButton(
              onPressed: s.loading ? null : () => _submit(context, ref),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                disabledBackgroundColor: AppColors.primary.withOpacity(0.6),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(context.sw(14)),
                ),
              ),
              child: s.loading
                  ? SizedBox(
                      height: context.sw(22),
                      width: context.sw(22),
                      child: const CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : const AppText(
                      'Sign in',
                      size: 16,
                      weight: FontWeight.w600,
                      color: Colors.white,
                    ),
            ),
          ),
          SizedBox(height: context.sh(20)),

          // Divider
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

          // Social buttons
          Row(
            children: [
              Expanded(
                child: _SocialButton(
                  label: 'Continue with Google',
                  icon: Icons.g_mobiledata_rounded,
                  onTap: s.loading ? null : () => _google(context, ref),
                ),
              ),
              SizedBox(width: context.sw(12)),
              // Expanded(
              //   child: _SocialButton(
              //     label: 'Phone OTP',
              //     icon: Icons.sms_outlined,
              //     onTap: () => Navigator.push(
              //       context,
              //       MaterialPageRoute(builder: (_) => const PhoneOtpScreen()),
              //     ),
              //   ),
              // ),
            ],
          ),
        ],
      ),
    );
  }

  void _showError(BuildContext context, String? msg) {
    if (msg == null || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  /// After a successful sign-in the AuthGate swaps the root to the home
  /// screen; pop anything pushed on top and clear stale credentials.
  void _done(BuildContext context, WidgetRef ref) {
    ref.invalidate(loginProvider);
    if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  Future<void> _submit(BuildContext context, WidgetRef ref) async {
    final ok = await ref.read(loginProvider.notifier).login();
    if (!context.mounted) return;
    if (ok) {
      _done(context, ref);
    } else {
      _showError(context, ref.read(loginProvider).error);
    }
  }

  Future<void> _google(BuildContext context, WidgetRef ref) async {
    final ok = await ref.read(loginProvider.notifier).google();
    if (!context.mounted) return;
    if (ok) {
      _done(context, ref);
    } else {
      _showError(
        context,
        ref.read(loginProvider).error ??
            'Google sign-in was cancelled. If you did not cancel it, the app '
                'still needs its SHA-1 added in Firebase (see SETUP).',
      );
    }
  }

  Future<void> _forgot(BuildContext context, WidgetRef ref) async {
    final email = await showTextPrompt(
      context,
      title: 'Reset password',
      initial: ref.read(loginProvider).email,
      hint: 'Your account email',
      action: 'Send link',
      keyboardType: TextInputType.emailAddress,
    );
    if (email == null || !context.mounted) return;
    final err = await ref.read(loginProvider.notifier).resetPassword(email);
    _showError(context, err ?? 'Password reset email sent to $email');
  }
}

class _SocialButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  const _SocialButton({required this.label, required this.icon, this.onTap});

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: context.sw(26), color: const Color(0xFF4285F4)),
      label: AppText(
        label,
        size: 13,
        weight: FontWeight.w600,
        color: AppColors.text,
      ),
      style: OutlinedButton.styleFrom(
        padding: EdgeInsets.symmetric(vertical: context.sh(12)),
        side: const BorderSide(color: AppColors.outline),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(context.sw(12)),
        ),
      ),
    );
  }
}

// ---------------- Sign up row ----------------
class _SignupRow extends StatelessWidget {
  const _SignupRow();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        AppText("New to ChatCall?", size: 13, color: AppColors.textSecondary),
        TextButton(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const RegisterScreen()),
            );
          },
          child: const AppText(
            'Create one',
            size: 13,
            weight: FontWeight.bold,
            color: AppColors.primary,
          ),
        ),
      ],
    );
  }
}
