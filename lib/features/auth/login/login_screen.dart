import 'package:connectingapp/const/color_constant.dart';
import 'package:connectingapp/const/common_text_widget.dart';
import 'package:connectingapp/const/size_constant.dart';
import 'package:connectingapp/features/auth/login/login_notifier.dart';
import 'package:connectingapp/features/auth/login/login_state.dart';
import 'package:connectingapp/features/auth/phone/phone_otp_screen.dart';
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
      backgroundColor: AppColors.bg,
      body: SingleChildScrollView(
        child: Column(
          children: [
            _Header(),
            Transform.translate(
              offset: Offset(0, -context.sh(40)),
              child: const _FormCard(),
            ),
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
      height: context.sh(300),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(context.sw(40)),
          bottomRight: Radius.circular(context.sw(40)),
        ),
      ),
      child: SafeArea(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  padding: EdgeInsets.all(context.sw(20)),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.chat_bubble_rounded,
                    size: context.sw(44),
                    color: AppColors.primary,
                  ),
                ),
                Positioned(
                  right: -context.sw(6),
                  bottom: -context.sw(2),
                  child: Container(
                    padding: EdgeInsets.all(context.sw(8)),
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: Icon(
                      Icons.call_rounded,
                      size: context.sw(16),
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: context.sh(16)),
            const AppText(
              'ChatCall',
              size: 28,
              weight: FontWeight.bold,
              color: Colors.white,
              align: TextAlign.center,
            ),
            SizedBox(height: context.sh(4)),
            const AppText(
              'Chat & call your people, free',
              size: 13,
              color: Colors.white70,
              align: TextAlign.center,
            ),
            SizedBox(height: context.sh(30)),
          ],
        ),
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

    return Container(
      margin: EdgeInsets.symmetric(horizontal: context.sw(20)),
      padding: EdgeInsets.all(context.sw(20)),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(context.sw(24)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AppText(
            'Welcome Back',
            size: 22,
            weight: FontWeight.bold,
            color: AppColors.text,
          ),
          SizedBox(height: context.sh(4)),
          AppText('Log in to continue', size: 13, color: Colors.grey.shade600),
          SizedBox(height: context.sh(20)),

          // Email
          AppTextFormField(
            label: 'Email',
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
                      'Log In',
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
                  label: 'Google',
                  icon: Icons.g_mobiledata_rounded,
                  onTap: s.loading ? null : () => _google(context, ref),
                ),
              ),
              SizedBox(width: context.sw(12)),
              Expanded(
                child: _SocialButton(
                  label: 'Phone OTP',
                  icon: Icons.sms_outlined,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const PhoneOtpScreen()),
                  ),
                ),
              ),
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
      _showError(context, ref.read(loginProvider).error);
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
      icon: Icon(icon, size: context.sw(24), color: AppColors.text),
      label: AppText(
        label,
        size: 13,
        weight: FontWeight.w600,
        color: AppColors.text,
      ),
      style: OutlinedButton.styleFrom(
        padding: EdgeInsets.symmetric(vertical: context.sh(12)),
        side: BorderSide(color: Colors.grey.shade300),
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
        AppText(
          "Don't have an account?",
          size: 13,
          color: Colors.grey.shade600,
        ),
        TextButton(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const RegisterScreen()),
            );
          },
          child: const AppText(
            'Sign Up',
            size: 13,
            weight: FontWeight.bold,
            color: AppColors.primary,
          ),
        ),
      ],
    );
  }
}
