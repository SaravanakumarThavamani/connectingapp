import 'package:connectingapp/const/color_constant.dart';
import 'package:connectingapp/const/common_text_widget.dart';
import 'package:connectingapp/const/size_constant.dart';
import 'package:connectingapp/features/chat/call_launcher.dart';
import 'package:connectingapp/features/chat/call_provider.dart';
import 'package:connectingapp/features/chat/chat_widget.dart';
import 'package:connectingapp/features/chat/group_call_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

class VideoCallScreen extends ConsumerWidget {
  final String name;
  final String? photoUrl;
  const VideoCallScreen({super.key, required this.name, this.photoUrl});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(callProvider);
    final n = ref.read(callProvider.notifier);
    watchCallEnded(context, ref);

    final remoteVisible = s.phase == CallPhase.connected;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFF1F2937),
        body: Stack(
          children: [
            // Remote video (always mounted so audio keeps playing)
            Positioned.fill(
              child: Container(
                color: const Color(0xFF374151),
                child: RTCVideoView(
                  n.remoteRenderer,
                  objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                ),
              ),
            ),

            // Avatar + status until the remote video is up
            if (!remoteVisible)
              Positioned.fill(
                child: Container(
                  color: const Color(0xFF374151),
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Avatar(name: name, photoUrl: photoUrl, size: 96),
                      SizedBox(height: context.sh(10)),
                      AppText(s.statusText, size: 13, color: Colors.white70),
                    ],
                  ),
                ),
              ),

            // Top bar
            SafeArea(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: context.sw(16),
                  vertical: context.sh(8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppText(
                          name,
                          size: 17,
                          weight: FontWeight.w600,
                          color: Colors.white,
                        ),
                        AppText(s.statusText, size: 13, color: Colors.white70),
                        if (s.headset)
                          Padding(
                            padding: EdgeInsets.only(top: context.sh(4)),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.headphones_rounded,
                                  size: 14,
                                  color: Colors.white,
                                ),
                                SizedBox(width: context.sw(4)),
                                const AppText(
                                  'Headset connected',
                                  size: 12,
                                  color: Colors.white,
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    IconButton(
                      onPressed: n.flipCam,
                      icon: const Icon(
                        Icons.cameraswitch_rounded,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Self preview
            Positioned(
              top: MediaQuery.paddingOf(context).top + context.sh(72),
              right: context.sw(16),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(context.sw(14)),
                child: Container(
                  width: context.sw(92),
                  height: context.sh(132),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFF4B5563),
                    borderRadius: BorderRadius.circular(context.sw(14)),
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: s.camOn
                      ? RTCVideoView(
                          n.localRenderer,
                          mirror: s.frontCam,
                          objectFit:
                              RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                        )
                      : const AppText(
                          'Camera off',
                          size: 12,
                          color: Colors.white,
                        ),
                ),
              ),
            ),

            // Controls
            Positioned(
              left: 0,
              right: 0,
              bottom: MediaQuery.paddingOf(context).bottom + context.sh(24),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CallButton(
                    icon: s.muted ? Icons.mic_off_rounded : Icons.mic_rounded,
                    active: s.muted,
                    size: 52,
                    onTap: n.toggleMute,
                  ),
                  SizedBox(width: context.sw(14)),
                  CallButton(
                    icon: s.camOn
                        ? Icons.videocam_rounded
                        : Icons.videocam_off_rounded,
                    active: !s.camOn,
                    size: 52,
                    onTap: n.toggleCam,
                  ),
                  SizedBox(width: context.sw(14)),
                  CallButton(
                    icon: s.headset && !s.speaker
                        ? Icons.headphones_rounded
                        : Icons.volume_up_rounded,
                    active: s.speaker,
                    size: 52,
                    onTap: n.toggleSpeaker,
                  ),
                  if (s.phase == CallPhase.connected) ...[
                    SizedBox(width: context.sw(14)),
                    CallButton(
                      icon: Icons.person_add_alt_1_rounded,
                      size: 52,
                      onTap: () => addPeopleToOneToOne(context, ref),
                    ),
                  ],
                  SizedBox(width: context.sw(14)),
                  CallButton(
                    icon: Icons.call_end_rounded,
                    color: AppColors.danger,
                    size: 52,
                    onTap: n.hangUp,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
