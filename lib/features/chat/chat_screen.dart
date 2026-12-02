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
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.text,
        elevation: 0,
        titleSpacing: 0,
        shape: const Border(bottom: BorderSide(color: AppColors.outline)),
        title: Row(
          children: [
            Avatar(name: name, photoUrl: photo, size: 40),
            SizedBox(width: context.sw(12)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(
                    name,
                    size: 16,
                    weight: FontWeight.w600,
                    color: AppColors.text,
                    maxLines: 1,
                  ),
                  AppText(
                    _lastSeenText(other),
                    size: 12,
                    color: (other?.online ?? false)
                        ? AppColors.accent
                        : AppColors.textSecondary,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Voice call',
            color: AppColors.primary,
            icon: const Icon(Icons.call_outlined),
            onPressed: () =>
                startCall(context, ref, chat: callChat, video: false),
          ),
          IconButton(
            tooltip: 'Video call',
            color: AppColors.primary,
            icon: const Icon(Icons.videocam_outlined),
            onPressed: () =>
                startCall(context, ref, chat: callChat, video: true),
          ),
          PopupMenuButton<String>(
            tooltip: 'More',
            onSelected: (v) async {
              if (v != 'clear') return;
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Clear chat?'),
                  content: const Text(
                    'All messages will be cleared from your chat. '
                    'The other person keeps their copy.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Clear'),
                    ),
                  ],
                ),
              );
              final me = ref.read(uidProvider);
              if (ok == true && me != null) {
                await ref
                    .read(chatRepositoryProvider)
                    .clearHistory(chat.id, me);
              }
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
          Expanded(child: _Messages(chatId: chat.id)),
          Consumer(
            builder: (context, ref, _) {
              final ready = ref.watch(friendshipsProvider).hasValue;
              final isFriend = ref
                  .watch(friendIdsProvider)
                  .contains(chat.otherUid);
              if (!ready || isFriend) {
                return _InputBar(chatId: chat.id, otherUid: chat.otherUid);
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
  const _Messages({required this.chatId});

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
          return Center(
            child: AppText('Say hi 👋', size: 14, color: AppColors.textSecondary),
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
              builder: (_, busy, __) =>
                  busy ? const LinearProgressIndicator(minHeight: 2) : const SizedBox.shrink(),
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
