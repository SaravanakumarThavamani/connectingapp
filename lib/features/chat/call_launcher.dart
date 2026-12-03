import 'package:connectingapp/core/friend_repository.dart';
import 'package:connectingapp/features/chat/call_provider.dart';
import 'package:connectingapp/features/chat/chat_provider.dart';
import 'package:connectingapp/features/chat/group_call_provider.dart';
import 'package:connectingapp/features/chat/vide_screen.dart';
import 'package:connectingapp/features/chat/voice_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Starts an outgoing call and opens the call screen.
void startCall(
  BuildContext context,
  WidgetRef ref, {
  required Chat chat,
  required bool video,
}) {
  if (ref.read(callProvider).phase != CallPhase.idle ||
      ref.read(groupCallProvider).phase != CallPhase.idle) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('You are already in a call')));
    return;
  }
  if (!ref.read(friendIdsProvider).contains(chat.otherUid)) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Add ${chat.name} as a friend to call them'),
      ),
    );
    return;
  }
  ref.read(callProvider.notifier).startOutgoing(chat: chat, video: video);
  openCallScreen(
    context,
    video: video,
    name: chat.name,
    photoUrl: chat.photoUrl,
  );
}

void openCallScreen(
  BuildContext context, {
  required bool video,
  required String name,
  String? photoUrl,
  bool replace = false,
}) {
  final route = MaterialPageRoute<void>(
    fullscreenDialog: true,
    builder: (_) => video
        ? VideoCallScreen(name: name, photoUrl: photoUrl)
        : VoiceCallScreen(name: name, photoUrl: photoUrl),
  );
  if (replace) {
    Navigator.pushReplacement(context, route);
  } else {
    Navigator.push(context, route);
  }
}

/// Closes a call screen once the call has ended (shows an error if any).
void closeCallScreen(BuildContext context, WidgetRef ref) {
  final s = ref.read(callProvider);
  if (s.phase != CallPhase.ended) return;
  final error = s.error;
  ref.read(callProvider.notifier).reset();
  if (!context.mounted) return;
  if (error != null) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(error)));
  }
  removeOwnRoute(context);
}

/// Closes the route that [context] belongs to, even if another screen has
/// already been pushed on top of it (for example when a call turns into a
/// group call).
void removeOwnRoute(BuildContext context) {
  final route = ModalRoute.of(context);
  if (route == null || !route.isActive) return;
  if (route.isCurrent) {
    Navigator.of(context).pop();
  } else {
    Navigator.of(context).removeRoute(route);
  }
}

/// Call this inside build() of a call screen.
void watchCallEnded(BuildContext context, WidgetRef ref) {
  ref.listen<CallState>(callProvider, (prev, next) {
    if (next.phase == CallPhase.ended) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => closeCallScreen(context, ref),
      );
    }
  });
  // Covers the case where the call already ended before this screen built.
  if (ref.read(callProvider).phase == CallPhase.ended) {
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => closeCallScreen(context, ref),
    );
  }
}
