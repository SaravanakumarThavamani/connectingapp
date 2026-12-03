import 'package:connectingapp/const/color_constant.dart';
import 'package:connectingapp/const/common_text_widget.dart';
import 'package:connectingapp/const/size_constant.dart';
import 'package:flutter/material.dart';

/// Shows a blocking "please wait" dialog while [action] runs, then closes it.
/// Returns true when [action] finished without an error. The dialog stays up
/// for at least a moment so it never just flashes.
Future<bool> runWithLoading(
  BuildContext context,
  String message,
  Future<void> Function() action,
) async {
  final nav = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    useRootNavigator: true,
    builder: (ctx) => PopScope(
      canPop: false,
      child: Dialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ctx.sw(20)),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: ctx.sw(22),
            vertical: ctx.sh(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 3),
              ),
              SizedBox(width: ctx.sw(16)),
              Flexible(
                child: AppText(
                  message,
                  size: 15,
                  weight: FontWeight.w600,
                  color: AppColors.text,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  final watch = Stopwatch()..start();
  var ok = true;
  try {
    await action();
  } catch (_) {
    ok = false;
  }
  final left = 450 - watch.elapsedMilliseconds;
  if (left > 0) await Future<void>.delayed(Duration(milliseconds: left));
  if (nav.mounted) nav.pop();
  return ok;
}
