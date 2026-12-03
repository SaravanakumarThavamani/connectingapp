import 'package:connectingapp/const/color_constant.dart';
import 'package:connectingapp/const/common_text_widget.dart';
import 'package:connectingapp/const/size_constant.dart';
import 'package:flutter/material.dart';

/// Professional confirmation dialog: round icon badge, centered title and
/// message, and two full-width buttons. Returns true when confirmed.
Future<bool> showAppConfirm(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  String cancelLabel = 'Cancel',
  IconData icon = Icons.help_outline_rounded,
  bool danger = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => _AppDialog(
      title: title,
      message: message,
      icon: icon,
      danger: danger,
      primaryLabel: confirmLabel,
      secondaryLabel: cancelLabel,
    ),
  );
  return ok ?? false;
}

/// Information / warning alert with a single button.
Future<void> showAppAlert(
  BuildContext context, {
  required String title,
  required String message,
  String okLabel = 'OK',
  IconData icon = Icons.info_outline_rounded,
  bool danger = false,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => _AppDialog(
      title: title,
      message: message,
      icon: icon,
      danger: danger,
      primaryLabel: okLabel,
    ),
  );
}

class _AppDialog extends StatelessWidget {
  final String title;
  final String message;
  final IconData icon;
  final bool danger;
  final String primaryLabel;
  final String? secondaryLabel;

  const _AppDialog({
    required this.title,
    required this.message,
    required this.icon,
    required this.danger,
    required this.primaryLabel,
    this.secondaryLabel,
  });

  @override
  Widget build(BuildContext context) {
    final tone = danger ? AppColors.danger : AppColors.primary;
    final soft = danger
        ? AppColors.danger.withValues(alpha: 0.10)
        : AppColors.primarySoft;
    final radius = BorderRadius.circular(context.sw(14));
    final btnPad = EdgeInsets.symmetric(vertical: context.sh(13));

    return Dialog(
      backgroundColor: AppColors.surface,
      insetPadding: EdgeInsets.symmetric(horizontal: context.sw(28)),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(context.sw(24)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            context.sw(22),
            context.sh(24),
            context.sw(22),
            context.sh(18),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: context.sw(60),
                height: context.sw(60),
                decoration: BoxDecoration(color: soft, shape: BoxShape.circle),
                child: Icon(icon, size: context.sw(28), color: tone),
              ),
              SizedBox(height: context.sh(16)),
              AppText(
                title,
                size: 18,
                weight: FontWeight.w800,
                color: AppColors.text,
                align: TextAlign.center,
              ),
              SizedBox(height: context.sh(8)),
              AppText(
                message,
                size: 14,
                color: AppColors.textSecondary,
                align: TextAlign.center,
                height: 1.45,
              ),
              SizedBox(height: context.sh(22)),
              Row(
                children: [
                  if (secondaryLabel != null) ...[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context, false),
                        style: OutlinedButton.styleFrom(
                          padding: btnPad,
                          side: const BorderSide(color: AppColors.outline),
                          shape: RoundedRectangleBorder(borderRadius: radius),
                        ),
                        child: AppText(
                          secondaryLabel,
                          size: 14,
                          weight: FontWeight.w700,
                          color: AppColors.text,
                        ),
                      ),
                    ),
                    SizedBox(width: context.sw(10)),
                  ],
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      style: FilledButton.styleFrom(
                        backgroundColor: tone,
                        padding: btnPad,
                        shape: RoundedRectangleBorder(borderRadius: radius),
                      ),
                      child: AppText(
                        primaryLabel,
                        size: 14,
                        weight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
