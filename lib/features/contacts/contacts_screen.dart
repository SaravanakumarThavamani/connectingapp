import 'package:connectingapp/const/color_constant.dart';
import 'package:connectingapp/const/common_text_widget.dart';
import 'package:connectingapp/const/gradient_header.dart';
import 'package:connectingapp/const/size_constant.dart';
import 'package:connectingapp/core/providers.dart';
import 'package:connectingapp/core/user_repository.dart';
import 'package:connectingapp/features/chat/call_launcher.dart';
import 'package:connectingapp/features/chat/chat_provider.dart';
import 'package:connectingapp/features/chat/chat_screen.dart';
import 'package:connectingapp/features/chat/chat_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ContactSearchNotifier extends Notifier<String> {
  @override
  String build() => '';
  void set(String v) => state = v;
}

final contactSearchProvider = NotifierProvider<ContactSearchNotifier, String>(
  ContactSearchNotifier.new,
);

/// Everyone registered in the app except me, filtered by search.
final contactsProvider = Provider<List<AppUser>>((ref) {
  final me = ref.watch(uidProvider);
  final q = ref.watch(contactSearchProvider).trim().toLowerCase();
  final all = ref.watch(allUsersProvider).asData?.value ?? const <AppUser>[];
  final list = all
      .where((u) => u.uid != me)
      .where(
        (u) =>
            q.isEmpty ||
            u.name.toLowerCase().contains(q) ||
            u.email.toLowerCase().contains(q) ||
            u.phone.contains(q),
      )
      .toList();
  list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return list;
});

/// Contacts tab. With [picker] = true it is a full page used to start a chat.
class ContactsScreen extends ConsumerWidget {
  final bool picker;
  const ContactsScreen({super.key, this.picker = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final users = ref.watch(contactsProvider);
    final loading = ref.watch(allUsersProvider).isLoading;
    final me = ref.watch(uidProvider);

    final body = Column(
      children: [
        TabHeader(
          title: picker ? 'New chat' : 'Contacts',
          onSearch: ref.read(contactSearchProvider.notifier).set,
          trailing: picker
              ? IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                )
              : null,
        ),
        Expanded(
          child: loading && users.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : users.isEmpty
              ? Center(
                  child: AppText(
                    'No contacts found',
                    size: 14,
                    color: Colors.grey.shade600,
                  ),
                )
              : ListView.separated(
                  padding: EdgeInsets.symmetric(vertical: context.sh(8)),
                  itemCount: users.length,
                  separatorBuilder: (_, __) => Divider(
                    height: 1,
                    indent: context.sw(76),
                    color: Colors.grey.shade200,
                  ),
                  itemBuilder: (context, i) {
                    final u = users[i];
                    final chat = Chat.forUser(me ?? '', u);
                    return ListTile(
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: context.sw(16),
                        vertical: context.sh(2),
                      ),
                      leading: Avatar(name: u.name, photoUrl: u.photoUrl),
                      title: AppText(
                        u.name,
                        size: 15,
                        weight: FontWeight.w600,
                        color: AppColors.text,
                      ),
                      subtitle: AppText(
                        u.online
                            ? 'Online'
                            : (u.email.isNotEmpty ? u.email : u.phone),
                        size: 12,
                        color: u.online
                            ? AppColors.accent
                            : Colors.grey.shade600,
                        maxLines: 1,
                      ),
                      trailing: picker
                          ? null
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(
                                    Icons.call_outlined,
                                    color: AppColors.primary,
                                  ),
                                  onPressed: () => startCall(
                                    context,
                                    ref,
                                    chat: chat,
                                    video: false,
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.videocam_outlined,
                                    color: AppColors.primary,
                                  ),
                                  onPressed: () => startCall(
                                    context,
                                    ref,
                                    chat: chat,
                                    video: true,
                                  ),
                                ),
                              ],
                            ),
                      onTap: () {
                        final route = MaterialPageRoute<void>(
                          builder: (_) => ChatScreen(chat: chat),
                        );
                        if (picker) {
                          Navigator.pushReplacement(context, route);
                        } else {
                          Navigator.push(context, route);
                        }
                      },
                    );
                  },
                ),
        ),
      ],
    );

    return picker
        ? Scaffold(backgroundColor: AppColors.bg, body: body)
        : body;
  }
}
