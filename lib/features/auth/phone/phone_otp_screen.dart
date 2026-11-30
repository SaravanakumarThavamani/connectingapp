import 'package:connectingapp/const/color_constant.dart';
import 'package:connectingapp/const/common_text_widget.dart';
import 'package:connectingapp/const/size_constant.dart';
import 'package:connectingapp/core/auth_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// ---------------- State ----------------
class PhoneOtpState {
  final String phone;
  final String code;
  final String? verificationId;
  final bool loading;
  final String? error;

  const PhoneOtpState({
    this.phone = '',
    this.code = '',
    this.verificationId,
    this.loading = false,
    this.error,
  });

  bool get codeSent => verificationId != null;

  PhoneOtpState copyWith({
    String? phone,
    String? code,
    String? verificationId,
    bool? loading,
    String? error,
    bool clearError = false,
    bool clearVerification = false,
  }) {
    return PhoneOtpState(
      phone: phone ?? this.phone,
      code: code ?? this.code,
      verificationId: clearVerification
          ? null
          : (verificationId ?? this.verificationId),
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

// ---------------- Notifier ----------------
class PhoneOtpNotifier extends Notifier<PhoneOtpState> {

  @override
  PhoneOtpState build() => const PhoneOtpState();

  void setPhone(String v) => state = state.copyWith(phone: v);
  void setCode(String v) => state = state.copyWith(code: v);
  void editNumber() =>
      state = state.copyWith(clearVerification: true, clearError: true);

  Future<void> sendCode(void Function() onSignedIn) async {
    final phone = state.phone.trim().replaceAll(' ', '');
    if (!RegExp(r'^\+[0-9]{10,15}$').hasMatch(phone)) {
      state = state.copyWith(
        error: 'Enter the number with country code, e.g. +919876543210',
      );
      return;
    }
    state = state.copyWith(loading: true, clearError: true);
    await ref
        .read(authRepositoryProvider)
        .verifyPhone(
          phone: phone,
          onCodeSent: (id) =>
              state = state.copyWith(loading: false, verificationId: id),
          onError: (msg) => state = state.copyWith(loading: false, error: msg),
          onAutoSignedIn: onSignedIn,
        );
  }

  Future<bool> confirm() async {
    final id = state.verificationId;
    if (id == null) return false;
    if (state.code.trim().length != 6) {
      state = state.copyWith(error: 'Enter the 6-digit code');
      return false;
    }
    state = state.copyWith(loading: true, clearError: true);
    try {
      await ref
          .read(authRepositoryProvider)
          .confirmOtp(
            verificationId: id,
            code: state.code,
            phone: state.phone.trim(),
          );
      state = state.copyWith(loading: false);
      return true;
    } catch (e) {
      state = state.copyWith(loading: false, error: AuthRepository.message(e));
      return false;
    }
  }
}

final phoneOtpProvider = NotifierProvider<PhoneOtpNotifier, PhoneOtpState>(
  PhoneOtpNotifier.new,
);

// ---------------- Screen ----------------
class PhoneOtpScreen extends ConsumerWidget {
  const PhoneOtpScreen({super.key});

  void _finish(BuildContext context, WidgetRef ref) {
    ref.invalidate(phoneOtpProvider);
    if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(phoneOtpProvider);
    final n = ref.read(phoneOtpProvider.notifier);

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        elevation: 0,
        foregroundColor: AppColors.text,
        title: const AppText(
          'Phone sign in',
          size: 17,
          weight: FontWeight.w600,
          color: AppColors.text,
        ),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(context.sw(20)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText(
              s.codeSent
                  ? 'Enter the 6-digit code sent to ${s.phone.trim()}'
                  : 'We will text you a verification code',
              size: 14,
              color: Colors.grey.shade700,
            ),
            SizedBox(height: context.sh(20)),
            if (!s.codeSent)
              AppTextFormField(
                label: 'Phone number',
                hint: '+919876543210',
                prefixIconData: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
                errorText: s.error,
                onChanged: n.setPhone,
                onSubmitted: (_) => n.sendCode(() => _finish(context, ref)),
              )
            else
              AppTextFormField(
                label: 'OTP code',
                hint: '123456',
                prefixIconData: Icons.sms_outlined,
                keyboardType: TextInputType.number,
                maxLength: 6,
                counterText: '',
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                errorText: s.error,
                onChanged: n.setCode,
              ),
            SizedBox(height: context.sh(20)),
            SizedBox(
              width: double.infinity,
              height: context.sh(52),
              child: ElevatedButton(
                onPressed: s.loading
                    ? null
                    : () async {
                        if (!s.codeSent) {
                          await n.sendCode(() => _finish(context, ref));
                        } else {
                          final ok = await n.confirm();
                          if (ok) _finish(context, ref);
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(context.sw(14)),
                  ),
                ),
                child: s.loading
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : AppText(
                        s.codeSent ? 'Verify & sign in' : 'Send code',
                        size: 16,
                        weight: FontWeight.w600,
                        color: Colors.white,
                      ),
              ),
            ),
            if (s.codeSent)
              TextButton(
                onPressed: n.editNumber,
                child: const Text('Use a different number'),
              ),
          ],
        ),
      ),
    );
  }
}
