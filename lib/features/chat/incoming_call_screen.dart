import 'dart:async';

import 'package:connectingapp/const/color_constant.dart';
import 'package:connectingapp/const/common_text_widget.dart';
import 'package:connectingapp/const/size_constant.dart';
import 'package:connectingapp/core/providers.dart';
import 'package:connectingapp/core/user_repository.dart';
import 'package:connectingapp/features/chat/call_launcher.dart';
import 'package:connectingapp/features/chat/call_provider.dart';
import 'package:connectingapp/features/chat/chat_widget.dart';
import 'package:connectingapp/features/chat/group_call_picker.dart';
import 'package:connectingapp/features/chat/group_call_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class IncomingCallScreen extends ConsumerStatefulWidget {
  final CallInfo call;
  const IncomingCallScreen({super.key, required this.call});

  @override
  ConsumerState<IncomingCallScreen> createState() => _IncomingCallScreenState();
}

class _IncomingCallScreenState extends ConsumerState<IncomingCallScreen> {
  bool _handled = false;
  Timer? _timeout;

  @override
  void initState() {
    super.initState();
    // Stop ringing after 45s (the caller marks it missed).
    _timeout = Timer(const Duration(seconds: 45), _dismiss);
  }

  @override
  void dispose() {
    _timeout?.cancel();
    super.dispose();
  }

  void _dismiss() {
    if (_handled || !mounted) return;
    _handled = true;
    if (Navigator.of(context).canPop()) Navigator.of(context).pop();
  }

  void _accept(String? photoUrl) {
    _handled = true;
    final c = widget.call;
    if (c.isGroup) {
      ref.read(groupCallProvider.notifier).acceptIncoming(c);
      openGroupCallScreen(context, replace: true);
      return;
    }
    ref.read(callProvider.notifier).acceptIncoming(c);
    openCallScreen(
      context,
      video: c.video,
      name: c.callerName,
      photoUrl: photoUrl,
      replace: true,
    );
  }

  void _decline() {
    _handled = true;
    if (widget.call.isGroup) {
      ref.read(groupCallProvider.notifier).decline(widget.call.id);
    } else {
      ref.read(callProvider.notifier).reject(widget.call.id);
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.call;
    final photo = ref.watch(userProvider(c.callerId)).asData?.value?.photoUrl;

    // Caller hung up / call timed out while ringing -> close.
    ref.listen<AsyncValue<List<CallInfo>>>(callsProvider, (_, next) {
      final list = next.asData?.value;
      if (list == null || _handled) return;
      final match = list.where((e) => e.id == c.id);
      if (match.isEmpty || match.first.status != 'ringing') {
        WidgetsBinding.instance.addPostFrameCallback((_) => _dismiss());
      }
    });

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.primaryDark,
        body: SafeArea(
          child: Column(
            children: [
              SizedBox(height: context.sh(64)),
              AppText(
                c.isGroup
                    ? (c.video
                          ? 'Incoming group video call'
                          : 'Incoming group voice call')
                    : (c.video ? 'Incoming video call' : 'Incoming voice call'),
                size: 14,
                color: Colors.white70,
              ),
              SizedBox(height: context.sh(36)),
              Avatar(name: c.callerName, photoUrl: photo, size: 130),
              SizedBox(height: context.sh(22)),
              AppText(
                c.callerName,
                size: 26,
                weight: FontWeight.bold,
                color: Colors.white,
              ),
              if (c.isGroup)
                Padding(
                  padding: EdgeInsets.only(top: context.sh(6)),
                  child: AppText(
                    'with ${c.memberNames.entries.where((e) => e.key != c.callerId && e.key != ref.read(uidProvider)).map((e) => e.value).join(', ')}',
                    size: 14,
                    color: Colors.white70,
                    maxLines: 2,
                  ),
                ),
              const Spacer(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  CallButton(
                    icon: Icons.call_end_rounded,
                    label: 'Decline',
                    color: AppColors.danger,
                    size: 68,
                    onTap: _decline,
                  ),
                  CallButton(
                    icon: c.video ? Icons.videocam_rounded : Icons.call_rounded,
                    label: 'Accept',
                    color: AppColors.accent,
                    size: 68,
                    onTap: () => _accept(photo),
                  ),
                ],
              ),
              SizedBox(height: context.sh(56)),
            ],
          ),
        ),
      ),
    );
  }
}
