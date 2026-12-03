import 'package:connectingapp/const/color_constant.dart';
import 'package:connectingapp/const/common_text_widget.dart';
import 'package:connectingapp/const/size_constant.dart';
import 'package:connectingapp/features/chat/call_launcher.dart';
import 'package:connectingapp/features/chat/call_provider.dart';
import 'package:connectingapp/features/chat/chat_widget.dart';
import 'package:connectingapp/features/chat/group_call_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class VoiceCallScreen extends ConsumerWidget {
  final String name;
  final String? photoUrl;
  const VoiceCallScreen({super.key, required this.name, this.photoUrl});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(callProvider);
    final n = ref.read(callProvider.notifier);
    watchCallEnded(context, ref);

    return PopScope(
      canPop: false, // leave with the red button so the call is ended cleanly
      child: Scaffold(
        backgroundColor: AppColors.primaryDark,
        body: SafeArea(
              child: Column(
                children: [
                  SizedBox(height: context.sh(48)),
                  const AppText('Voice call', size: 13, color: Colors.white70),
                  SizedBox(height: context.sh(32)),
                  Avatar(name: name, photoUrl: photoUrl, size: 120),
                  SizedBox(height: context.sh(20)),
                  AppText(
                    name,
                    size: 24,
                    weight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  SizedBox(height: context.sh(6)),
                  AppText(s.statusText, size: 15, color: Colors.white70),
                  if (s.headset)
                    Padding(
                      padding: EdgeInsets.only(top: context.sh(10)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.headphones_rounded,
                            size: 16,
                            color: Colors.white,
                          ),
                          SizedBox(width: context.sw(6)),
                          const AppText(
                            'Headset connected',
                            size: 13,
                            color: Colors.white,
                          ),
                        ],
                      ),
                    ),
                  const Spacer(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      CallButton(
                        icon: s.muted
                            ? Icons.mic_off_rounded
                            : Icons.mic_rounded,
                        label: s.muted ? 'Unmute' : 'Mute',
                        active: s.muted,
                        onTap: n.toggleMute,
                      ),
                      CallButton(
                        icon: s.headset && !s.speaker
                            ? Icons.headphones_rounded
                            : Icons.volume_up_rounded,
                        label: s.headset && !s.speaker ? 'Headset' : 'Speaker',
                        active: s.speaker,
                        onTap: n.toggleSpeaker,
                      ),
                      if (s.phase == CallPhase.connected)
                        CallButton(
                          icon: Icons.person_add_alt_1_rounded,
                          label: 'Add',
                          onTap: () => addPeopleToOneToOne(context, ref),
                        ),
                    ],
                  ),
                  SizedBox(height: context.sh(28)),
                  CallButton(
                    icon: Icons.call_end_rounded,
                    color: AppColors.danger,
                    size: 68,
                    onTap: n.hangUp,
                  ),
                  SizedBox(height: context.sh(36)),
                ],
              ),
            ),
      ),
    );
  }
}
