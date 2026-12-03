import 'package:connectingapp/const/app_button.dart';
import 'package:connectingapp/const/auth_layout.dart';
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
class RegisterScreen extends ConsumerWidget {
  const RegisterScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(registerProvider);
    final n = ref.read(registerProvider.notifier);

    return AuthScaffold(
      showBack: true,
      title: 'Create your account',
      subtitle: 'Join in a minute, then add friends to chat and call.',
      footer: const _LoginRow(),
      children: [
        AppTextFormField(
          label: 'Full name',
          hint: 'John Doe',
          prefixIconData: Icons.person_outline,
          textCapitalization: TextCapitalization.words,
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
              s.obscureConfirm
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              size: 20,
            ),
            onPressed: n.toggleObscureConfirm,
          ),
          textInputAction: TextInputAction.done,
          errorText: s.confirmError,
          onChanged: n.setConfirm,
          onSubmitted: (_) => _submit(context, ref),
        ),
        SizedBox(height: context.sh(12)),
        Row(
          children: [
            SizedBox(
              width: context.sw(24),
              height: context.sw(24),
              child: Checkbox(
                value: s.agree,
                onChanged: n.toggleAgree,
                activeColor: AppColors.primary,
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
            child: AppText(s.agreeError!, size: 12, color: AppColors.danger),
          ),
        SizedBox(height: context.sh(18)),
        AppButton(
          label: 'Sign Up',
          loading: s.loading,
          onPressed: () => _submit(context, ref),
        ),
      ],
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
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      }
    }
  }
}

// ---------------- Log in row ----------------
class _LoginRow extends StatelessWidget {
  const _LoginRow();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: context.sh(24)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const AppText(
            'Already have an account?',
            size: 13,
            color: AppColors.textSecondary,
          ),
          TextButton(
            onPressed: () => Navigator.maybePop(context),
            child: const AppText(
              'Log In',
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
