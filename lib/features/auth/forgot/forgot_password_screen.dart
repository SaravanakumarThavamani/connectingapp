import 'dart:async';

import 'package:connectingapp/const/app_button.dart';
import 'package:connectingapp/const/color_constant.dart';
import 'package:connectingapp/const/common_text_widget.dart';
import 'package:connectingapp/const/gradient_header.dart';
import 'package:connectingapp/const/size_constant.dart';
import 'package:connectingapp/core/auth_repository.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Forgot password: enter email -> link sent confirmation with resend
/// (30 s cooldown). The card is centered on the screen.
///
/// Pass [emailController] (the login screen's controller) to share one email
/// field with the login screen: what is typed here shows on login and back.
/// Without it, a private controller is created from [initialEmail].
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  final TextEditingController? emailController;
  final String initialEmail;
  const ForgotPasswordScreen({
    super.key,
    this.emailController,
    this.initialEmail = '',
  });

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  static const _cooldownSeconds = 30;
  static final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  late final TextEditingController _email;
  late final bool _ownsController;
  bool _loading = false;
  bool _sent = false;
  String? _error;
  int _cooldown = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.emailController == null;
    _email =
        widget.emailController ??
        TextEditingController(text: widget.initialEmail.trim());
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (_ownsController) _email.dispose(); // the login screen owns the shared one
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _cooldown = _cooldownSeconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _cooldown--);
      if (_cooldown <= 0) t.cancel();
    });
  }

  Future<void> _send({bool resend = false}) async {
    final email = _email.text.trim();
    if (!_emailRe.hasMatch(email)) {
      setState(() => _error = 'Enter a valid email');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).sendPasswordReset(email);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _sent = true;
      });
      _startCooldown();
      if (resend) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Reset email sent again')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e is FirebaseAuthException && e.code == 'user-not-found'
            ? 'No account found with that email.'
            : AuthRepository.message(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: gradientAppBar(_sent ? 'Check your email' : 'Forgot password'),
      body: SafeArea(
        child: CenteredScroll(
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.all(context.sw(20)),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(context.sw(24)),
              boxShadow: AppShadows.card,
            ),
            child: _sent ? _sentView(context) : _formView(context),
          ),
        ),
      ),
    );
  }

  Widget _badge(BuildContext context, IconData icon) => Center(
    child: Container(
      width: context.sw(72),
      height: context.sw(72),
      decoration: const BoxDecoration(
        color: AppColors.primarySoft,
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: context.sw(34), color: AppColors.primary),
    ),
  );

  Widget _formView(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _badge(context, Icons.lock_reset_rounded),
      SizedBox(height: context.sh(16)),
      const Center(
        child: AppText(
          'Forgot your password?',
          size: 20,
          weight: FontWeight.w800,
          color: AppColors.text,
          align: TextAlign.center,
        ),
      ),
      SizedBox(height: context.sh(6)),
      const Center(
        child: AppText(
          "Enter your account email and we'll send you a link to reset it.",
          size: 13,
          color: AppColors.textSecondary,
          align: TextAlign.center,
          height: 1.4,
        ),
      ),
      SizedBox(height: context.sh(20)),
      AppTextFormField(
        controller: _email,
        label: 'Email',
        hint: 'you@example.com',
        prefixIconData: Icons.email_outlined,
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.done,
        autofocus: _email.text.trim().isEmpty,
        errorText: _error,
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
        onSubmitted: (_) => _send(),
      ),
      SizedBox(height: context.sh(18)),
      AppButton(
        label: 'Send reset link',
        icon: Icons.send_rounded,
        loading: _loading,
        onPressed: _send,
      ),
      SizedBox(height: context.sh(6)),
      Center(
        child: TextButton(
          onPressed: () => Navigator.maybePop(context),
          child: const AppText(
            'Back to sign in',
            size: 13,
            weight: FontWeight.w700,
            color: AppColors.primary,
          ),
        ),
      ),
    ],
  );

  Widget _sentView(BuildContext context) {
    final canResend = _cooldown <= 0 && !_loading;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _badge(context, Icons.mark_email_read_outlined),
        SizedBox(height: context.sh(16)),
        const Center(
          child: AppText(
            "We've sent a reset link to",
            size: 13,
            color: AppColors.textSecondary,
            align: TextAlign.center,
          ),
        ),
        SizedBox(height: context.sh(4)),
        Center(
          child: AppText(
            _email.text.trim(),
            size: 15,
            weight: FontWeight.w700,
            color: AppColors.text,
            align: TextAlign.center,
          ),
        ),
        SizedBox(height: context.sh(16)),
        Container(
          padding: EdgeInsets.all(context.sw(12)),
          decoration: BoxDecoration(
            color: AppColors.bg,
            borderRadius: BorderRadius.circular(context.sw(14)),
          ),
          child: const AppText(
            "Can't find it? Check your spam or junk folder. The link works for "
            'a limited time, so use it soon.',
            size: 12,
            color: AppColors.textSecondary,
            height: 1.4,
          ),
        ),
        SizedBox(height: context.sh(18)),
        AppButton(
          label: 'Back to sign in',
          onPressed: () => Navigator.maybePop(context),
        ),
        SizedBox(height: context.sh(10)),
        SizedBox(
          width: double.infinity,
          height: context.sh(48),
          child: OutlinedButton(
            onPressed: canResend ? () => _send(resend: true) : null,
            style: OutlinedButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(context.sw(16)),
              ),
            ),
            child: AppText(
              _cooldown > 0 ? 'Resend in ${_cooldown}s' : 'Resend email',
              size: 14,
              weight: FontWeight.w600,
              color: canResend ? AppColors.primary : AppColors.hint,
            ),
          ),
        ),
        Center(
          child: TextButton(
            onPressed: () => setState(() => _sent = false),
            child: const AppText(
              'Wrong email? Change it',
              size: 12,
              weight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}
