import 'package:connectingapp/const/color_constant.dart';
import 'package:connectingapp/const/common_text_widget.dart';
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
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        context.sw(16),
        MediaQuery.paddingOf(context).top + context.sh(12),
        context.sw(16),
        context.sh(16),
      ),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(context.sw(28)),
          bottomRight: Radius.circular(context.sw(28)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const AppText(
                'Chats',
                size: 24,
                weight: FontWeight.bold,
                color: Colors.white,
              ),
              IconButton(
                tooltip: 'New chat',
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const ContactsScreen(picker: true),
                  ),
                ),
                icon: const Icon(Icons.add_rounded, color: Colors.white),
              ),
            ],
          ),
          SizedBox(height: context.sh(8)),
          TextField(
            onChanged: ref.read(chatSearchProvider.notifier).set,
            style: const TextStyle(color: Colors.white),
            cursorColor: Colors.white,
            decoration: InputDecoration(
              hintText: 'Search',
              hintStyle: const TextStyle(color: Colors.white70),
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: Colors.white70,
              ),
              filled: true,
              fillColor: Colors.white.withOpacity(0.2),
              contentPadding: EdgeInsets.symmetric(vertical: context.sh(12)),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(context.sw(14)),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ],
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
      return Center(
        child: AppText(
          'No chats yet. Tap + to start one.',
          size: 14,
          color: Colors.grey.shade600,
        ),
      );
    }

    return ListView.separated(
      padding: EdgeInsets.symmetric(vertical: context.sh(8)),
      itemCount: chats.length,
      separatorBuilder: (_, __) => Divider(
        height: 1,
        indent: context.sw(76),
        color: Colors.grey.shade200,
      ),
      itemBuilder: (context, i) => _ChatTile(chat: chats[i]),
    );
  }
}

class _ChatTile extends StatelessWidget {
  final Chat chat;
  const _ChatTile({required this.chat});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ChatScreen(chat: chat)),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: context.sw(16),
          vertical: context.sh(10),
        ),
        child: Row(
          children: [
            ChatAvatar(chat: chat),
            SizedBox(width: context.sw(12)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(
                    chat.name,
                    size: 15,
                    weight: FontWeight.w600,
                    color: AppColors.text,
                    maxLines: 1,
                  ),
                  SizedBox(height: context.sh(2)),
                  AppText(
                    chat.lastMessage,
                    size: 13,
                    color: Colors.grey.shade600,
                    maxLines: 1,
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                AppText(chat.time, size: 11, color: Colors.grey.shade600),
                if (chat.unread > 0) ...[
                  SizedBox(height: context.sh(4)),
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: context.sw(7),
                      vertical: context.sh(2),
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      borderRadius: BorderRadius.circular(context.sw(10)),
                    ),
                    child: AppText(
                      '${chat.unread}',
                      size: 11,
                      weight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
