import 'package:connectingapp/const/app_button.dart';
import 'package:connectingapp/const/color_constant.dart';
import 'package:connectingapp/const/common_text_widget.dart';
import 'package:connectingapp/const/gradient_header.dart';
import 'package:connectingapp/const/size_constant.dart';
import 'package:connectingapp/core/auth_repository.dart';
import 'package:connectingapp/features/auth/forgot/forgot_password_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Change the password inside the app: current password + new password.
/// (No email link needed.)
class ChangePasswordScreen extends ConsumerStatefulWidget {
  final String email;
  const ChangePasswordScreen({super.key, required this.email});

  @override
  ConsumerState<ChangePasswordScreen> createState() =>
      _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();

  bool _showCurrent = false;
  bool _showNew = false;
  bool _showConfirm = false;
  bool _loading = false;
  bool _done = false;

  String? _currentErr;
  String? _newErr;
  String? _confirmErr;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  /// 0..4
  int get _score {
    final p = _new.text;
    var s = 0;
    if (p.length >= 8) s++;
    if (RegExp(r'[a-z]').hasMatch(p) && RegExp(r'[A-Z]').hasMatch(p)) s++;
    if (RegExp(r'\d').hasMatch(p)) s++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(p)) s++;
    return s;
  }

  bool _validate() {
    String? c, n, f;
    if (_current.text.isEmpty) c = 'Enter your current password';
    if (_new.text.length < 8) {
      n = 'Use at least 8 characters';
    } else if (_new.text == _current.text) {
      n = 'New password must be different from the current one';
    }
    if (_confirm.text != _new.text) f = 'Passwords do not match';
    setState(() {
      _currentErr = c;
      _newErr = n;
      _confirmErr = f;
    });
    return c == null && n == null && f == null;
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_validate()) return;
    setState(() => _loading = true);
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw FirebaseAuthException(code: 'no-current-user');
      }
      final credential = EmailAuthProvider.credential(
        email: widget.email,
        password: _current.text,
      );
      await user.reauthenticateWithCredential(credential);
      await user.updatePassword(_new.text);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _done = true;
      });
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
          _currentErr = 'Current password is incorrect';
        } else if (e.code == 'weak-password') {
          _newErr = 'That password is too weak';
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AuthRepository.message(e))),
          );
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AuthRepository.message(e))),
      );
    }
  }

  Widget _pwField({
    required TextEditingController controller,
    required String label,
    required bool visible,
    required VoidCallback onToggle,
    String? error,
    TextInputAction action = TextInputAction.next,
    ValueChanged<String>? onChanged,
    ValueChanged<String>? onSubmitted,
  }) {
    return AppTextFormField(
      controller: controller,
      label: label,
      prefixIconData: Icons.lock_outline,
      obscureText: !visible,
      textInputAction: action,
      errorText: error,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      suffixIcon: IconButton(
        icon: Icon(
          visible ? Icons.visibility_outlined : Icons.visibility_off_outlined,
          size: 20,
        ),
        onPressed: onToggle,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: gradientAppBar('Change password'),
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.all(context.sw(16)),
          child: _done ? _success(context) : _form(context),
        ),
      ),
    );
  }

  Widget _card(BuildContext context, List<Widget> children) => Container(
    width: double.infinity,
    padding: EdgeInsets.all(context.sw(18)),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(context.sw(20)),
      boxShadow: AppShadows.card,
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
  );

  Widget _form(BuildContext context) {
    final score = _score;
    final labels = ['Too short', 'Weak', 'Fair', 'Good', 'Strong'];
    final colors = [
      AppColors.hint,
      AppColors.danger,
      AppColors.warning,
      AppColors.accent,
      AppColors.accent,
    ];
    final hasText = _new.text.isNotEmpty;

    return Column(
      children: [
        _card(context, [
          const AppText(
            'Choose a strong password',
            size: 16,
            weight: FontWeight.w700,
            color: AppColors.text,
          ),
          SizedBox(height: context.sh(4)),
          const AppText(
            'Enter your current password, then the new one. You stay signed in.',
            size: 13,
            color: AppColors.textSecondary,
            height: 1.4,
          ),
          SizedBox(height: context.sh(18)),
          _pwField(
            controller: _current,
            label: 'Current password',
            visible: _showCurrent,
            onToggle: () => setState(() => _showCurrent = !_showCurrent),
            error: _currentErr,
            onChanged: (_) {
              if (_currentErr != null) setState(() => _currentErr = null);
            },
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ForgotPasswordScreen(initialEmail: widget.email),
                ),
              ),
              child: const AppText(
                'Forgot current password?',
                size: 12,
                weight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
          ),
          _pwField(
            controller: _new,
            label: 'New password',
            visible: _showNew,
            onToggle: () => setState(() => _showNew = !_showNew),
            error: _newErr,
            onChanged: (_) => setState(() => _newErr = null),
          ),
          if (hasText) ...[
            SizedBox(height: context.sh(10)),
            Row(
              children: [
                for (var i = 0; i < 4; i++)
                  Expanded(
                    child: Container(
                      height: context.sh(5),
                      margin: EdgeInsets.only(right: i < 3 ? context.sw(6) : 0),
                      decoration: BoxDecoration(
                        color: i < score ? colors[score] : AppColors.outline,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                SizedBox(width: context.sw(10)),
                AppText(
                  labels[score],
                  size: 12,
                  weight: FontWeight.w600,
                  color: colors[score],
                ),
              ],
            ),
          ],
          SizedBox(height: context.sh(6)),
          const AppText(
            'Tip: 8+ characters with upper and lower case letters, numbers and a symbol.',
            size: 11,
            color: AppColors.hint,
            height: 1.4,
          ),
          SizedBox(height: context.sh(14)),
          _pwField(
            controller: _confirm,
            label: 'Confirm new password',
            visible: _showConfirm,
            onToggle: () => setState(() => _showConfirm = !_showConfirm),
            error: _confirmErr,
            action: TextInputAction.done,
            onChanged: (_) {
              if (_confirmErr != null) setState(() => _confirmErr = null);
            },
            onSubmitted: (_) => _submit(),
          ),
          SizedBox(height: context.sh(20)),
          AppButton(
            label: 'Update password',
            icon: Icons.lock_reset_rounded,
            loading: _loading,
            onPressed: _submit,
          ),
        ]),
      ],
    );
  }

  Widget _success(BuildContext context) => _card(context, [
    SizedBox(height: context.sh(8)),
    Center(
      child: Container(
        width: context.sw(76),
        height: context.sw(76),
        decoration: BoxDecoration(
          color: AppColors.accent.withValues(alpha: 0.14),
          shape: BoxShape.circle,
        ),
        child: Icon(
          Icons.check_rounded,
          size: context.sw(40),
          color: AppColors.accent,
        ),
      ),
    ),
    SizedBox(height: context.sh(18)),
    const Center(
      child: AppText(
        'Password updated',
        size: 20,
        weight: FontWeight.w800,
        color: AppColors.text,
      ),
    ),
    SizedBox(height: context.sh(6)),
    const Center(
      child: AppText(
        'Use your new password the next time you sign in.',
        size: 13,
        color: AppColors.textSecondary,
        align: TextAlign.center,
        height: 1.4,
      ),
    ),
    SizedBox(height: context.sh(22)),
    AppButton(label: 'Done', onPressed: () => Navigator.pop(context)),
  ]);
}
