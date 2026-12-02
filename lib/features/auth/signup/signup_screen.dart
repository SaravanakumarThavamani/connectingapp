import 'package:connectingapp/const/color_constant.dart';
import 'package:connectingapp/const/common_text_widget.dart';
import 'package:connectingapp/const/size_constant.dart';
import 'package:connectingapp/features/auth/signup/signup_notifier.dart';
import 'package:connectingapp/features/auth/signup/signup_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final registerProvider = NotifierProvider<RegisterNotifier, RegisterState>(
  RegisterNotifier.new,
);

// ---------------- Screen ----------------
class RegisterScreen extends StatelessWidget {
  const RegisterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SingleChildScrollView(
        child: Column(
          children: [
            const _Header(),
            const _FormCard(),
            SizedBox(height: context.sh(8)),
            const _LoginRow(),
            SizedBox(height: context.sh(24)),
          ],
        ),
      ),
    );
  }
}

// ---------------- Header ----------------
class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: EdgeInsets.only(bottom: context.sh(24)),
      padding: EdgeInsets.fromLTRB(
        context.sw(8),
        MediaQuery.paddingOf(context).top + context.sh(8),
        context.sw(24),
        context.sh(30),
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
          IconButton(
            onPressed: () => Navigator.maybePop(context),
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          ),
          Padding(
            padding: EdgeInsets.only(left: context.sw(16), top: context.sh(8)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const AppText(
                  'Create your account',
                  size: 30,
                  weight: FontWeight.w700,
                  color: Colors.white,
                  letterSpacing: -0.8,
                ),
                SizedBox(height: context.sh(8)),
                const AppText(
                  'Join in a minute, then add friends to chat and call.',
                  size: 15,
                  color: Colors.white70,
                  height: 1.4,
                ),
              ],
            ),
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
    final s = ref.watch(registerProvider);
    final n = ref.read(registerProvider.notifier);

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: context.sw(24)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [

          AppTextFormField(
            label: 'Full name',
            hint: 'John Doe',
            prefixIconData: Icons.person_outline,
            textInputAction: TextInputAction.next,
            errorText: s.nameError,
            onChanged: n.setName,
          ),
          SizedBox(height: context.sh(14)),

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

          AppTextFormField(
            label: 'Phone number',
            hint: '+91 98765 43210',
            prefixIconData: Icons.phone_outlined,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            errorText: s.phoneError,
            onChanged: n.setPhone,
          ),
          SizedBox(height: context.sh(14)),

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
            textInputAction: TextInputAction.next,
            errorText: s.passwordError,
            onChanged: n.setPassword,
          ),
          SizedBox(height: context.sh(14)),

          AppTextFormField(
            label: 'Confirm password',
            hint: '••••••',
            prefixIconData: Icons.lock_outline,
            obscureText: s.obscureConfirm,
            suffixIcon: IconButton(
              icon: Icon(
                s.obscureConfirm ? Icons.visibility_off : Icons.visibility,
                size: 20,
              ),
              onPressed: n.toggleObscureConfirm,
            ),
            textInputAction: TextInputAction.done,
            errorText: s.confirmError,
            onChanged: n.setConfirm,
            onSubmitted: (_) => _submit(context, ref),
          ),
          SizedBox(height: context.sh(10)),

          // Terms
          Row(
            children: [
              SizedBox(
                width: context.sw(24),
                height: context.sw(24),
                child: Checkbox(
                  value: s.agree,
                  onChanged: n.toggleAgree,
                  activeColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
              SizedBox(width: context.sw(8)),
              const Expanded(
                child: AppText(
                  'I agree to the Terms and Privacy Policy',
                  size: 12,
                  color: AppColors.text,
                ),
              ),
            ],
          ),
          if (s.agreeError != null)
            Padding(
              padding: EdgeInsets.only(top: context.sh(4)),
              child: AppText(s.agreeError!, size: 12, color: Colors.redAccent),
            ),
          SizedBox(height: context.sh(16)),

          // Sign up button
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
                      'Sign Up',
                      size: 16,
                      weight: FontWeight.w600,
                      color: Colors.white,
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _submit(BuildContext context, WidgetRef ref) async {
    final ok = await ref.read(registerProvider.notifier).register();
    if (!context.mounted) return;
    if (ok) {
      ref.invalidate(registerProvider);
      // AuthGate now shows the home screen; remove Register from the stack.
      Navigator.of(context).popUntil((r) => r.isFirst);
    } else {
      final err = ref.read(registerProvider).error;
      if (err != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(err)));
      }
    }
  }
}

// ---------------- Log in row ----------------
class _LoginRow extends StatelessWidget {
  const _LoginRow();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        AppText(
          'Already have an account?',
          size: 13,
          color: AppColors.textSecondary,
        ),
        TextButton(
          onPressed: () => Navigator.maybePop(context),
          child: const AppText(
            'Log In',
            size: 13,
            weight: FontWeight.bold,
            color: AppColors.primary,
          ),
        ),
      ],
    );
  }
}
