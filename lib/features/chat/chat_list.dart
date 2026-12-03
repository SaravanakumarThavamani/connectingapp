import 'package:connectingapp/const/color_constant.dart';
import 'package:connectingapp/const/common_text_widget.dart';
import 'package:connectingapp/const/gradient_header.dart';
import 'package:connectingapp/const/size_constant.dart';
import 'package:connectingapp/features/chat/chat_provider.dart';
import 'package:connectingapp/features/chat/chat_screen.dart';
import 'package:connectingapp/features/chat/chat_widget.dart';
import 'package:connectingapp/features/contacts/contacts_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ChatListScreen extends StatelessWidget {
  const ChatListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        _Header(),
        Expanded(child: _ChatList()),
      ],
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chats = ref.watch(chatListProvider);
    final unread = chats.fold<int>(0, (sum, c) => sum + c.unread);
    final subtitle = chats.isEmpty
        ? 'Start a conversation'
        : unread > 0
        ? '$unread unread message${unread == 1 ? '' : 's'}'
        : 'All caught up';

    return TabHeader(
      title: 'Chats',
      subtitle: subtitle,
      onSearch: ref.read(chatSearchProvider.notifier).set,
      searchHint: 'Search chats',
      trailing: HeaderIconButton(
        tooltip: 'New chat',
        icon: Icons.edit_square,
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ContactsScreen(picker: true)),
        ),
      ),
    );
  }
}

class _ChatList extends ConsumerWidget {
  const _ChatList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chats = ref.watch(chatListProvider);
    final loading = ref.watch(rawChatsProvider).isLoading;

    if (loading && chats.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (chats.isEmpty) {
      return const EmptyState(
        icon: Icons.chat_bubble_outline_rounded,
        title: 'No conversations yet',
        hint: 'Tap the pencil icon to pick a contact and say hello.',
      );
    }

    return ListView.separated(
      padding: EdgeInsets.fromLTRB(
        context.sw(12),
        context.sh(12),
        context.sw(12),
        context.sh(8),
      ),
      itemCount: chats.length,
      separatorBuilder: (_, __) => const SizedBox.shrink(),
      itemBuilder: (context, i) => _ChatTile(chat: chats[i]),
    );
  }
}

class _ChatTile extends StatelessWidget {
  final Chat chat;
  const _ChatTile({required this.chat});

  @override
  Widget build(BuildContext context) {
    final unread = chat.unread > 0;
    return ListCard(
      child: InkWell(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ChatScreen(chat: chat)),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: context.sw(16),
          vertical: context.sh(12),
        ),
        child: Row(
          children: [
            ChatAvatar(chat: chat, size: 52),
            SizedBox(width: context.sw(14)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(
                    chat.name,
                    size: 16,
                    weight: FontWeight.w600,
                    color: AppColors.text,
                    maxLines: 1,
                  ),
                  SizedBox(height: context.sh(3)),
                  AppText(
                    chat.lastMessage,
                    size: 14,
                    weight: unread ? FontWeight.w500 : FontWeight.w400,
                    color: unread ? AppColors.text : AppColors.textSecondary,
                    maxLines: 1,
                  ),
                ],
              ),
            ),
            SizedBox(width: context.sw(10)),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                AppText(
                  chat.time,
                  size: 12,
                  weight: unread ? FontWeight.w600 : FontWeight.w400,
                  color: unread ? AppColors.primary : AppColors.hint,
                ),
                if (unread) ...[
                  SizedBox(height: context.sh(6)),
                  Container(
                    constraints: BoxConstraints(minWidth: context.sw(20)),
                    padding: EdgeInsets.symmetric(
                      horizontal: context.sw(6),
                      vertical: context.sh(2),
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(context.sw(10)),
                    ),
                    child: AppText(
                      chat.unread > 99 ? '99+' : '${chat.unread}',
                      size: 11,
                      weight: FontWeight.w700,
                      color: Colors.white,
                      align: TextAlign.center,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    ));
  }
}
