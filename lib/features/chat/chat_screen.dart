import 'dart:io';

import 'package:connectingapp/const/color_constant.dart';
import 'package:connectingapp/const/common_text_widget.dart';
import 'package:connectingapp/const/size_constant.dart';
import 'package:connectingapp/core/friend_repository.dart';
import 'package:connectingapp/core/image_codec.dart';
import 'package:connectingapp/core/providers.dart';
import 'package:connectingapp/core/user_repository.dart';
import 'package:connectingapp/features/chat/call_launcher.dart';
import 'package:connectingapp/features/chat/chat_provider.dart';
import 'package:connectingapp/features/chat/chat_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

String _lastSeenText(AppUser? u) {
  if (u == null) return '';
  if (u.online) return 'Online';
  final t = u.lastSeen;
  if (t == null) return 'Offline';
  return 'Last seen ${formatChatTime(t)}';
}

class ChatScreen extends ConsumerStatefulWidget {
  final Chat chat;
  const ChatScreen({super.key, required this.chat});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  bool _clearing = false;

  /// Clears the chat with an in-place loading state: the messages stay visible
  /// under a soft overlay (no pop-up dialog, no blank white screen), then the
  /// empty chat with the "Say hi" replies appears.
  Future<void> _clearChat(String me) async {
    setState(() => _clearing = true);
    var ok = true;
    try {
      await Future.wait([
        ref.read(chatRepositoryProvider).clearHistory(widget.chat.id, me),
        Future<void>.delayed(const Duration(milliseconds: 700)),
      ]);
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    setState(() => _clearing = false);
    // ScaffoldMessenger.of(context).showSnackBar(
    //   SnackBar(content: Text(ok ? 'Chat cleared' : 'Could not clear the chat')),
    // );
  }

  void _markRead() {
    final me = ref.read(uidProvider);
    if (me == null) return;
    ref.read(chatRepositoryProvider).markRead(widget.chat.id, me);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _markRead());
  }

  @override
  Widget build(BuildContext context) {
    final chat = widget.chat;
    final other = ref.watch(userProvider(chat.otherUid)).asData?.value;
    final name = other?.name ?? chat.name;
    final photo = other?.photoUrl ?? chat.photoUrl;
    final callChat = Chat(
      id: chat.id,
      otherUid: chat.otherUid,
      name: name,
      photoUrl: photo,
    );

    // Mark as read whenever a new message from the other person arrives
    // while this screen is open.
    ref.listen<AsyncValue<List<Message>>>(messagesProvider(chat.id), (_, next) {
      final list = next.asData?.value;
      if (list != null && list.isNotEmpty && !list.last.mine) _markRead();
    });

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.primaryDark,
        foregroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 0,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        flexibleSpace: Container(
          decoration: const BoxDecoration(gradient: AppColors.gradient),
        ),
        title: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Avatar(name: name, photoUrl: photo, size: 40),
                if (other?.online ?? false)
                  Positioned(
                    right: -1,
                    bottom: -1,
                    child: Container(
                      width: context.sw(12),
                      height: context.sw(12),
                      decoration: BoxDecoration(
                        color: AppColors.accent,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.primaryDark,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            SizedBox(width: context.sw(12)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(
                    name,
                    size: 16,
                    weight: FontWeight.w700,
                    color: Colors.white,
                    maxLines: 1,
                  ),
                  AppText(
                    _lastSeenText(other),
                    size: 12,
                    color: (other?.online ?? false)
                        ? const Color(0xFF8FF0C4)
                        : Colors.white70,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Voice call',
            icon: const Icon(Icons.call_outlined),
            onPressed: () =>
                startCall(context, ref, chat: callChat, video: false),
          ),
          IconButton(
            tooltip: 'Video call',
            icon: const Icon(Icons.videocam_outlined),
            onPressed: () =>
                startCall(context, ref, chat: callChat, video: true),
          ),
          PopupMenuButton<String>(
            tooltip: 'More',
            onSelected: (v) async {
              if (v != 'clear') return;
              final me = ref.read(uidProvider);
              if (me == null || !mounted) return;
              await _clearChat(me);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'clear', child: Text('Clear chat')),
            ],
          ),
          SizedBox(width: context.sw(4)),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                _Messages(
                  chatId: chat.id,
                  otherUid: chat.otherUid,
                  name: name,
                  photoUrl: photo,
                ),
                if (_clearing)
                  Positioned.fill(
                    child: AbsorbPointer(
                      child: Container(
                        color: AppColors.bg.withValues(alpha: 0.75),
                        alignment: Alignment.center,
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: context.sw(22),
                            vertical: context.sh(16),
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(context.sw(16)),
                            boxShadow: AppShadows.card,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 3,
                                ),
                              ),
                              SizedBox(width: context.sw(14)),
                              const AppText(
                                'Clearing chat…',
                                size: 15,
                                weight: FontWeight.w600,
                                color: AppColors.text,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Consumer(
            builder: (context, ref, _) {
              final ready = ref.watch(friendshipsProvider).hasValue;
              final isFriend = ref
                  .watch(friendIdsProvider)
                  .contains(chat.otherUid);
              if (!ready || isFriend) {
                return IgnorePointer(
                  ignoring: _clearing,
                  child: Opacity(
                    opacity: _clearing ? 0.5 : 1,
                    child: _InputBar(chatId: chat.id, otherUid: chat.otherUid),
                  ),
                );
              }
              return _NotFriendsBar(name: name);
            },
          ),
        ],
      ),
    );
  }
}

class _Messages extends ConsumerWidget {
  final String chatId;
  final String otherUid;
  final String name;
  final String? photoUrl;
  const _Messages({
    required this.chatId,
    required this.otherUid,
    required this.name,
    this.photoUrl,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(messagesProvider(chatId));

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: AppText(
          'Could not load messages',
          size: 14,
          color: AppColors.textSecondary,
        ),
      ),
      data: (messages) {
        if (messages.isEmpty) {
          return _EmptyChat(
            chatId: chatId,
            otherUid: otherUid,
            name: name,
            photoUrl: photoUrl,
          );
        }
        final reversed = messages.reversed.toList();
        return ListView.builder(
          reverse: true, // newest at the bottom, no scroll controller needed
          padding: EdgeInsets.symmetric(
            horizontal: context.sw(12),
            vertical: context.sh(12),
          ),
          itemCount: reversed.length,
          itemBuilder: (_, i) => _Bubble(message: reversed[i]),
        );
      },
    );
  }
}

/// Shown when the conversation has no messages: tap a quick reply to send the
/// first message ("Say hi").
class _EmptyChat extends ConsumerWidget {
  final String chatId;
  final String otherUid;
  final String name;
  final String? photoUrl;
  const _EmptyChat({
    required this.chatId,
    required this.otherUid,
    required this.name,
    this.photoUrl,
  });

  static const _quick = <(String, String)>[
    ('👋 Say hi', 'Hi 👋'),
    ('Hello!', 'Hello!'),
    ('How are you?', 'How are you?'),
  ];

  void _send(BuildContext context, WidgetRef ref, String text) {
    final me = ref.read(uidProvider);
    if (me == null) return;
    ref
        .read(chatRepositoryProvider)
        .sendText(chatId, me, otherUid, text)
        .catchError((_) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Message failed to send')),
            );
          }
        });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ready = ref.watch(friendshipsProvider).hasValue;
    final isFriend = ref.watch(friendIdsProvider).contains(otherUid);
    final canSend = !ready || isFriend;

    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: context.sw(32)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Avatar(name: name, photoUrl: photoUrl, size: 88),
            SizedBox(height: context.sh(14)),
            AppText(
              name,
              size: 18,
              weight: FontWeight.w700,
              color: AppColors.text,
              align: TextAlign.center,
              maxLines: 1,
            ),
            SizedBox(height: context.sh(6)),
            AppText(
              canSend
                  ? 'No messages yet. Break the ice with a quick hello.'
                  : 'Become friends from the People tab to start chatting.',
              size: 14,
              color: AppColors.textSecondary,
              align: TextAlign.center,
              height: 1.4,
            ),
            if (canSend) ...[
              SizedBox(height: context.sh(18)),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: context.sw(8),
                runSpacing: context.sh(8),
                children: [
                  for (final q in _quick)
                    Material(
                      color: AppColors.surface,
                      shape: const StadiumBorder(
                        side: BorderSide(color: AppColors.outline),
                      ),
                      child: InkWell(
                        customBorder: const StadiumBorder(),
                        onTap: () => _send(context, ref, q.$2),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: context.sw(16),
                            vertical: context.sh(10),
                          ),
                          child: AppText(
                            q.$1,
                            size: 14,
                            weight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final Message message;
  const _Bubble({required this.message});

  @override
  Widget build(BuildContext context) {
    if (message.isCall) {
      return Center(
        child: Container(
          margin: EdgeInsets.symmetric(vertical: context.sh(6)),
          padding: EdgeInsets.symmetric(
            horizontal: context.sw(12),
            vertical: context.sh(6),
          ),
          decoration: BoxDecoration(
            color: AppColors.primarySoft,
            borderRadius: BorderRadius.circular(context.sw(12)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                message.video ? Icons.videocam_rounded : Icons.call_rounded,
                size: context.sw(16),
                color: AppColors.textSecondary,
              ),
              SizedBox(width: context.sw(6)),
              AppText(
                '${message.text}  ·  ${formatHm(message.time)}',
                size: 12,
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ),
      );
    }

    final mine = message.mine;
    final radius = BorderRadius.only(
      topLeft: Radius.circular(context.sw(18)),
      topRight: Radius.circular(context.sw(18)),
      bottomLeft: Radius.circular(mine ? context.sw(18) : context.sw(4)),
      bottomRight: Radius.circular(mine ? context.sw(4) : context.sw(18)),
    );

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.symmetric(vertical: context.sh(3)),
        padding: message.isImage
            ? EdgeInsets.all(context.sw(4))
            : EdgeInsets.symmetric(
                horizontal: context.sw(13),
                vertical: context.sh(9),
              ),
        constraints: BoxConstraints(maxWidth: context.sw(260)),
        decoration: BoxDecoration(
          color: mine ? AppColors.primary : AppColors.surface,
          borderRadius: radius,
          border: mine ? null : Border.all(color: AppColors.outline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (message.isImage && message.imageUrl != null)
              GestureDetector(
                onTap: () => _openImage(context, message.imageUrl!),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(context.sw(12)),
                  child: Image(
                    image: imageProviderFor(message.imageUrl!),
                    width: context.sw(240),
                    fit: BoxFit.cover,
                    loadingBuilder: (c, child, p) => p == null
                        ? child
                        : SizedBox(
                            width: context.sw(240),
                            height: context.sw(160),
                            child: const Center(
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                    errorBuilder: (_, __, ___) => SizedBox(
                      width: context.sw(240),
                      height: context.sw(100),
                      child: const Center(child: Icon(Icons.broken_image)),
                    ),
                  ),
                ),
              )
            else
              Align(
                alignment: Alignment.centerLeft,
                child: AppText(
                  message.text,
                  size: 15,
                  height: 1.35,
                  color: mine ? Colors.white : AppColors.text,
                ),
              ),
            SizedBox(height: context.sh(2)),
            Padding(
              padding: message.isImage
                  ? EdgeInsets.only(right: context.sw(6), bottom: 2)
                  : EdgeInsets.zero,
              child: AppText(
                formatHm(message.time),
                size: 10,
                color: mine ? Colors.white70 : AppColors.hint,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openImage(BuildContext context, String url) {
    showDialog<void>(
      context: context,
      builder: (_) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                child: Image(image: imageProviderFor(url)),
              ),
            ),
            SafeArea(
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Needs a TextEditingController (init/dispose), so it is a ConsumerStatefulWidget.
// No setState is used anywhere (upload progress uses a ValueNotifier).
class _InputBar extends ConsumerStatefulWidget {
  final String chatId;
  final String otherUid;
  const _InputBar({required this.chatId, required this.otherUid});

  @override
  ConsumerState<_InputBar> createState() => _InputBarState();
}

class _InputBarState extends ConsumerState<_InputBar> {
  final _ctrl = TextEditingController();
  final _uploading = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _ctrl.dispose();
    _uploading.dispose();
    super.dispose();
  }

  void _send() {
    final me = ref.read(uidProvider);
    final text = _ctrl.text;
    if (me == null || text.trim().isEmpty) return;
    _ctrl.clear();
    ref
        .read(chatRepositoryProvider)
        .sendText(widget.chatId, me, widget.otherUid, text)
        .catchError((_) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Message failed to send')),
            );
          }
        });
  }

  Future<void> _pickImage() async {
    final me = ref.read(uidProvider);
    if (me == null) return;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (_) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_rounded),
              title: const Text('Camera'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: const Text('Gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    final picked = await ImagePicker().pickImage(
      source: source,
      imageQuality: 50,
      maxWidth: 720,
    );
    if (picked == null) return;

    _uploading.value = true;
    try {
      await ref
          .read(chatRepositoryProvider)
          .sendImage(widget.chatId, me, widget.otherUid, File(picked.path));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not send the photo')),
        );
      }
    } finally {
      _uploading.value = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.outline)),
        ),
        padding: EdgeInsets.symmetric(
          horizontal: context.sw(10),
          vertical: context.sh(8),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ValueListenableBuilder<bool>(
              valueListenable: _uploading,
              builder: (_, busy, __) => busy
                  ? const LinearProgressIndicator(minHeight: 2)
                  : const SizedBox.shrink(),
            ),
            Row(
              children: [
                IconButton(
                  onPressed: _pickImage,
                  icon: const Icon(
                    Icons.add_photo_alternate_outlined,
                    color: AppColors.textSecondary,
                  ),
                ),
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    textInputAction: TextInputAction.send,
                    textCapitalization: TextCapitalization.sentences,
                    onSubmitted: (_) => _send(),
                    decoration: InputDecoration(
                      hintText: 'Write a message',
                      hintStyle: const TextStyle(color: AppColors.hint),
                      filled: true,
                      fillColor: AppColors.field,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: context.sw(16),
                        vertical: context.sh(10),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(context.sw(24)),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                SizedBox(width: context.sw(8)),
                InkWell(
                  onTap: _send,
                  customBorder: const CircleBorder(),
                  child: Container(
                    width: context.sw(42),
                    height: context.sw(42),
                    decoration: const BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.send_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _NotFriendsBar extends StatelessWidget {
  final String name;
  const _NotFriendsBar({required this.name});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(
          horizontal: context.sw(16),
          vertical: context.sh(14),
        ),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.outline)),
        ),
        child: AppText(
          'You and $name are not friends. Send or accept a friend request '
          'from the People tab to chat and call.',
          size: 13,
          color: AppColors.textSecondary,
          align: TextAlign.center,
          height: 1.4,
        ),
      ),
    );
  }
}
