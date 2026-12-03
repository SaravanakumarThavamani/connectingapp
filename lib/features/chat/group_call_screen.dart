import 'package:connectingapp/const/color_constant.dart';
import 'package:connectingapp/const/common_text_widget.dart';
import 'package:connectingapp/const/size_constant.dart';
import 'package:connectingapp/features/chat/call_launcher.dart';
import 'package:connectingapp/features/chat/call_provider.dart';
import 'package:connectingapp/features/chat/chat_widget.dart';
import 'package:connectingapp/features/chat/group_call_picker.dart';
import 'package:connectingapp/features/chat/group_call_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

/// Group voice / video call screen (up to 8 people).
class GroupCallScreen extends ConsumerWidget {
  const GroupCallScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(groupCallProvider);
    final n = ref.read(groupCallProvider.notifier);

    // Tell me when somebody joins or leaves.
    ref.listen<GroupCallState>(groupCallProvider, (prev, next) {
      if (prev == null || next.phase != CallPhase.connected) return;
      final msgs = <String>[
        for (final u in next.left.difference(prev.left))
          '${next.names[u] ?? 'Someone'} left the call',
        if (prev.phase == CallPhase.connected)
          for (final u in next.joined.difference(prev.joined))
            if (next.names.containsKey(u))
              '${next.names[u]} joined the call',
      ];
      if (msgs.isEmpty) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(msgs.join('\n'))));
    });

    ref.listen<GroupCallState>(groupCallProvider, (prev, next) {
      if (next.phase == CallPhase.ended) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _close(context, ref),
        );
      }
    });
    if (s.phase == CallPhase.ended) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _close(context, ref));
    }

    // People who hung up disappear from the grid; the call goes on.
    final others = s.names.entries
        .where((e) => !s.left.contains(e.key))
        .toList();
    final total = others.length + 1;
    final cols = total <= 2 ? 1 : (total <= 6 ? 2 : 3);
    final headsetShown = s.headset && !s.speaker;

    return PopScope(
      canPop: false, // leave with the red button so the call ends cleanly
      child: Scaffold(
        backgroundColor: s.video ? const Color(0xFF1F2937) : AppColors.primaryDark,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  context.sw(16),
                  context.sh(8),
                  context.sw(16),
                  context.sh(8),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppText(
                            s.title.isEmpty ? 'Group call' : s.title,
                            size: 17,
                            weight: FontWeight.w600,
                            color: Colors.white,
                            maxLines: 1,
                          ),
                          AppText(
                            '${s.video ? 'Group video' : 'Group voice'} · ${s.statusText}'
                            '${s.joined.length > 1 ? ' · ${s.joined.length} in call' : ''}',
                            size: 13,
                            color: Colors.white70,
                          ),
                        ],
                      ),
                    ),
                    if (s.headset)
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: context.sw(10),
                          vertical: context.sh(4),
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(context.sw(20)),
                        ),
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
                              'Headset',
                              size: 12,
                              color: Colors.white,
                            ),
                          ],
                        ),
                      ),
                    if (s.video)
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
              Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: context.sw(10)),
                  child: GridView.count(
                    crossAxisCount: cols,
                    mainAxisSpacing: context.sw(8),
                    crossAxisSpacing: context.sw(8),
                    childAspectRatio: s.video
                        ? (cols == 3 ? 0.62 : 0.78)
                        : (cols == 3 ? 0.9 : 1.0),
                    children: [
                      for (final e in others)
                        _Tile(
                          uid: e.key,
                          name: e.value,
                          state: s,
                          renderer: n.renderers[e.key],
                        ),
                      _SelfTile(state: s, renderer: n.localRenderer),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.only(
                  top: context.sh(8),
                  bottom: context.sh(20),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CallButton(
                      icon: s.muted ? Icons.mic_off_rounded : Icons.mic_rounded,
                      active: s.muted,
                      size: 52,
                      onTap: n.toggleMute,
                    ),
                    if (s.video) ...[
                      SizedBox(width: context.sw(14)),
                      CallButton(
                        icon: s.camOn
                            ? Icons.videocam_rounded
                            : Icons.videocam_off_rounded,
                        active: !s.camOn,
                        size: 52,
                        onTap: n.toggleCam,
                      ),
                    ],
                    SizedBox(width: context.sw(14)),
                    CallButton(
                      icon: headsetShown
                          ? Icons.headphones_rounded
                          : Icons.volume_up_rounded,
                      active: s.speaker,
                      size: 52,
                      onTap: n.toggleSpeaker,
                    ),
                    SizedBox(width: context.sw(14)),
                    CallButton(
                      icon: Icons.person_add_alt_1_rounded,
                      size: 52,
                      onTap: () => showAddPeoplePicker(context, ref),
                    ),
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
      ),
    );
  }

  void _close(BuildContext context, WidgetRef ref) {
    final s = ref.read(groupCallProvider);
    if (s.phase != CallPhase.ended) return;
    final error = s.error;
    ref.read(groupCallProvider.notifier).reset();
    if (!context.mounted) return;
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
    }
    removeOwnRoute(context);
  }
}

class _Tile extends StatelessWidget {
  final String uid;
  final String name;
  final GroupCallState state;
  final RTCVideoRenderer? renderer;
  const _Tile({
    required this.uid,
    required this.name,
    required this.state,
    required this.renderer,
  });

  @override
  Widget build(BuildContext context) {
    final showVideo =
        state.video && renderer != null && state.streams.contains(uid);
    final connected = state.connected.contains(uid);
    return ClipRRect(
      borderRadius: BorderRadius.circular(context.sw(14)),
      child: Container(
        color: const Color(0xFF374151),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (showVideo)
              RTCVideoView(
                renderer!,
                objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
              )
            else
              Center(
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: connected ? AppColors.accent : Colors.transparent,
                      width: 3,
                    ),
                  ),
                  child: Avatar(name: name, size: state.joined.length > 6 ? 54 : 72),
                ),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: context.sw(10),
                  vertical: context.sh(6),
                ),
                color: Colors.black45,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      name,
                      size: 13,
                      weight: FontWeight.w600,
                      color: Colors.white,
                      maxLines: 1,
                    ),
                    AppText(
                      state.peerStatus(uid),
                      size: 11,
                      color: Colors.white70,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SelfTile extends StatelessWidget {
  final GroupCallState state;
  final RTCVideoRenderer renderer;
  const _SelfTile({required this.state, required this.renderer});

  @override
  Widget build(BuildContext context) {
    final showVideo = state.video && state.camOn;
    return ClipRRect(
      borderRadius: BorderRadius.circular(context.sw(14)),
      child: Container(
        color: const Color(0xFF4B5563),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (showVideo)
              RTCVideoView(
                renderer,
                mirror: state.frontCam,
                objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
              )
            else
              Center(
                child: Icon(
                  state.muted ? Icons.mic_off_rounded : Icons.person_rounded,
                  size: 44,
                  color: Colors.white70,
                ),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: context.sw(10),
                  vertical: context.sh(6),
                ),
                color: Colors.black45,
                child: const AppText(
                  'You',
                  size: 13,
                  weight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
