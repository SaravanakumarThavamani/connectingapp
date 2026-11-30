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
      backgroundColor: AppColors.bg,
      body: SingleChildScrollView(
        child: Column(
          children: [
            const _Header(),
            Transform.translate(
              offset: Offset(0, -context.sh(40)),
              child: const _FormCard(),
            ),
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
      height: context.sh(240),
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
        child: Stack(
          children: [
            // Back button
            Positioned(
              left: context.sw(8),
              top: context.sh(4),
              child: IconButton(
                onPressed: () => Navigator.maybePop(context),
                icon: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  size: context.sw(20),
                  color: Colors.white,
                ),
              ),
            ),
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        padding: EdgeInsets.all(context.sw(16)),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.person_add_alt_1_rounded,
                          size: context.sw(36),
                          color: AppColors.primary,
                        ),
                      ),
                      Positioned(
                        right: -context.sw(6),
                        bottom: -context.sw(2),
                        child: Container(
                          padding: EdgeInsets.all(context.sw(7)),
                          decoration: BoxDecoration(
                            color: AppColors.accent,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: Icon(
                            Icons.chat_bubble_rounded,
                            size: context.sw(14),
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: context.sh(12)),
                  const AppText(
                    'Join ChatCall',
                    size: 26,
                    weight: FontWeight.bold,
                    color: Colors.white,
                    align: TextAlign.center,
                  ),
                  SizedBox(height: context.sh(4)),
                  const AppText(
                    'Create your account in a minute',
                    size: 13,
                    color: Colors.white70,
                    align: TextAlign.center,
                  ),
                  SizedBox(height: context.sh(30)),
                ],
              ),
            ),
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
    final s = ref.watch(registerProvider);
    final n = ref.read(registerProvider.notifier);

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
            'Create account',
            size: 22,
            weight: FontWeight.bold,
            color: AppColors.text,
          ),
          SizedBox(height: context.sh(4)),
          AppText(
            'Sign up to start chatting and calling',
            size: 13,
            color: Colors.grey.shade600,
          ),
          SizedBox(height: context.sh(20)),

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
          color: Colors.grey.shade600,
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
