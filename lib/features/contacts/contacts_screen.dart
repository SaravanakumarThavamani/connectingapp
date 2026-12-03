import 'package:connectingapp/const/app_dialog.dart';
import 'package:connectingapp/const/color_constant.dart';
import 'package:connectingapp/const/common_text_widget.dart';
import 'package:connectingapp/const/gradient_header.dart';
import 'package:connectingapp/const/size_constant.dart';
import 'package:connectingapp/core/friend_repository.dart';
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

final usersByIdProvider = Provider<Map<String, AppUser>>((ref) {
  final all = ref.watch(allUsersProvider).asData?.value ?? const <AppUser>[];
  return {for (final u in all) u.uid: u};
});

bool _matches(AppUser u, String q) =>
    q.isEmpty ||
    u.name.toLowerCase().contains(q) ||
    u.email.toLowerCase().contains(q);

int _byName(AppUser a, AppUser b) =>
    a.name.toLowerCase().compareTo(b.name.toLowerCase());

/// My accepted friends, filtered by the search box.
final contactsProvider = Provider<List<AppUser>>((ref) {
  final q = ref.watch(contactSearchProvider).trim().toLowerCase();
  final users = ref.watch(usersByIdProvider);
  final list = <AppUser>[
    for (final id in ref.watch(friendIdsProvider))
      if (users[id] != null && _matches(users[id]!, q)) users[id]!,
  ]..sort(_byName);
  return list;
});

/// Everyone who is not me and not yet a friend (for the Find tab).
final discoverProvider = Provider<List<AppUser>>((ref) {
  final me = ref.watch(uidProvider);
  final q = ref.watch(contactSearchProvider).trim().toLowerCase();
  final friends = ref.watch(friendIdsProvider);
  final all = ref.watch(allUsersProvider).asData?.value ?? const <AppUser>[];
  final list = all
      .where((u) => u.uid != me && !friends.contains(u.uid) && _matches(u, q))
      .toList()
    ..sort(_byName);
  return list;
});

void _toast(BuildContext context, String msg) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

Future<void> _run(
  BuildContext context,
  Future<void> Function() action, {
  String? done,
}) async {
  try {
    await action();
    if (done != null) _toast(context, done);
  } catch (_) {
    _toast(context, 'Something went wrong. Please try again.');
  }
}

/// People tab: Friends / Requests / Find. With [picker] = true it is a full
/// page (friends only) used to start a new chat.
class ContactsScreen extends ConsumerWidget {
  final bool picker;
  const ContactsScreen({super.key, this.picker = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (picker) return const _PickerPage();

    final incoming = ref.watch(incomingRequestsProvider).length;
    final friends = ref.watch(friendIdsProvider).length;

    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          TabHeader(
            title: 'People',
            subtitle: incoming > 0
                ? '$incoming new request${incoming == 1 ? '' : 's'}'
                : friends == 0
                ? 'Find people to chat with'
                : '$friends friend${friends == 1 ? '' : 's'}',
            searchHint: 'Search by name or email',
            onSearch: ref.read(contactSearchProvider.notifier).set,
          ),
          Material(
            color: AppColors.surface,
            child: TabBar(
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.textSecondary,
              indicatorColor: AppColors.primary,
              indicatorSize: TabBarIndicatorSize.label,
              dividerColor: AppColors.outline,
              labelStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
              tabs: [
                const Tab(text: 'Friends'),
                Tab(
                  child: Badge(
                    isLabelVisible: incoming > 0,
                    label: Text('$incoming'),
                    backgroundColor: AppColors.danger,
                    offset: const Offset(14, -6),
                    child: const Text('Requests'),
                  ),
                ),
                const Tab(text: 'Find people'),
              ],
            ),
          ),
          const Expanded(
            child: TabBarView(
              children: [_FriendsTab(), _RequestsTab(), _FindTab()],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- picker
class _PickerPage extends ConsumerWidget {
  const _PickerPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(uidProvider) ?? '';
    final users = ref.watch(contactsProvider);
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          TabHeader(
            title: 'New chat',
            subtitle: 'Pick a friend to message',
            onSearch: ref.read(contactSearchProvider.notifier).set,
            trailing: HeaderIconButton(
              icon: Icons.close_rounded,
              tooltip: 'Close',
              onPressed: () => Navigator.pop(context),
            ),
          ),
          Expanded(
            child: users.isEmpty
                ? const EmptyState(
                    icon: Icons.group_add_outlined,
                    title: 'No friends yet',
                    hint:
                        'Add people from the People tab. You can chat and call once they accept.',
                  )
                : ListView.separated(
                    padding: EdgeInsets.fromLTRB(context.sw(12), context.sh(12), context.sw(12), context.sh(8)),
                    itemCount: users.length,
                    separatorBuilder: (_, __) => const SizedBox.shrink(),
                    itemBuilder: (context, i) {
                      final u = users[i];
                      return _PersonTile(
                        user: u,
                        onTap: () => Navigator.pushReplacement(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                ChatScreen(chat: Chat.forUser(me, u)),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- friends
class _FriendsTab extends ConsumerWidget {
  const _FriendsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(uidProvider) ?? '';
    final users = ref.watch(contactsProvider);
    final loading = ref.watch(friendshipsProvider).isLoading;

    if (loading && users.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (users.isEmpty) {
      return const EmptyState(
        icon: Icons.people_outline_rounded,
        title: 'No friends yet',
        hint: 'Open "Find people", send a request, and start chatting as soon as it is accepted.',
      );
    }
    return ListView.separated(
      padding: EdgeInsets.fromLTRB(context.sw(12), context.sh(12), context.sw(12), context.sh(8)),
      itemCount: users.length,
      separatorBuilder: (_, __) =>
          const SizedBox.shrink(),
      itemBuilder: (context, i) {
        final u = users[i];
        final chat = Chat.forUser(me, u);
        return _PersonTile(
          user: u,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => ChatScreen(chat: chat)),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _MiniIcon(
                icon: Icons.call_outlined,
                tooltip: 'Voice call',
                onTap: () => startCall(context, ref, chat: chat, video: false),
              ),
              _MiniIcon(
                icon: Icons.videocam_outlined,
                tooltip: 'Video call',
                onTap: () => startCall(context, ref, chat: chat, video: true),
              ),
              PopupMenuButton<String>(
                icon: const Icon(
                  Icons.more_vert_rounded,
                  color: AppColors.textSecondary,
                ),
                onSelected: (_) async {
                  final f = ref.read(friendshipWithProvider(u.uid));
                  if (f == null) return;
                  final ok = await _confirm(
                    context,
                    'Remove ${u.name}?',
                    'You will no longer be able to chat or call each other.',
                    'Remove',
                  );
                  if (ok && context.mounted) {
                    await _run(
                      context,
                      () => ref.read(friendRepositoryProvider).remove(f.id),
                      done: '${u.name} removed',
                    );
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'remove', child: Text('Remove friend')),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

// --------------------------------------------------------------- requests
class _RequestsTab extends ConsumerWidget {
  const _RequestsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(uidProvider) ?? '';
    final users = ref.watch(usersByIdProvider);
    final incoming = ref.watch(incomingRequestsProvider);
    final outgoing = ref.watch(outgoingRequestsProvider);
    final repo = ref.read(friendRepositoryProvider);

    if (incoming.isEmpty && outgoing.isEmpty) {
      return const EmptyState(
        icon: Icons.mark_email_unread_outlined,
        title: 'No pending requests',
        hint: 'Friend requests you send or receive will appear here.',
      );
    }

    final children = <Widget>[];
    if (incoming.isNotEmpty) {
      children.add(const _SectionLabel('Wants to be your friend'));
      for (final f in incoming) {
        final u = users[f.otherUid(me)];
        if (u == null) continue;
        children.add(
          _PersonTile(
            user: u,
            subtitle: 'Sent you a request',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _PillButton(
                  label: 'Accept',
                  filled: true,
                  onTap: () => _run(
                    context,
                    () => repo.accept(f.id),
                    done: 'You and ${u.name} are now friends',
                  ),
                ),
                SizedBox(width: context.sw(6)),
                _PillButton(
                  label: 'Decline',
                  onTap: () => _run(context, () => repo.remove(f.id)),
                ),
              ],
            ),
          ),
        );
      }
    }
    if (outgoing.isNotEmpty) {
      children.add(const _SectionLabel('Sent by you'));
      for (final f in outgoing) {
        final u = users[f.otherUid(me)];
        if (u == null) continue;
        children.add(
          _PersonTile(
            user: u,
            subtitle: 'Waiting for them to accept',
            trailing: _PillButton(
              label: 'Cancel',
              onTap: () => _run(context, () => repo.remove(f.id)),
            ),
          ),
        );
      }
    }
    return ListView(
      padding: EdgeInsets.fromLTRB(context.sw(12), context.sh(4), context.sw(12), context.sh(16)),
      children: children,
    );
  }
}

// ------------------------------------------------------------------- find
class _FindTab extends ConsumerWidget {
  const _FindTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(uidProvider) ?? '';
    final users = ref.watch(discoverProvider);
    final loading = ref.watch(allUsersProvider).isLoading;
    final repo = ref.read(friendRepositoryProvider);

    if (loading && users.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (users.isEmpty) {
      return const EmptyState(
        icon: Icons.search_rounded,
        title: 'Nobody to add',
        hint: 'People who sign up to ChatCall will show up here.',
      );
    }
    return ListView.separated(
      padding: EdgeInsets.fromLTRB(context.sw(12), context.sh(12), context.sw(12), context.sh(8)),
      itemCount: users.length,
      separatorBuilder: (_, __) =>
          const SizedBox.shrink(),
      itemBuilder: (context, i) {
        final u = users[i];
        return Consumer(
          builder: (context, ref, _) {
            final f = ref.watch(friendshipWithProvider(u.uid));
            final status = f?.statusFor(me) ?? FriendStatus.none;
            final Widget action;
            switch (status) {
              case FriendStatus.requestSent:
                action = _PillButton(
                  label: 'Requested',
                  onTap: () => _run(context, () => repo.remove(f!.id)),
                );
              case FriendStatus.requestReceived:
                action = _PillButton(
                  label: 'Accept',
                  filled: true,
                  onTap: () => _run(
                    context,
                    () => repo.accept(f!.id),
                    done: 'You and ${u.name} are now friends',
                  ),
                );
              case FriendStatus.friends:
              case FriendStatus.none:
                action = _PillButton(
                  label: 'Add',
                  filled: true,
                  icon: Icons.person_add_alt_1_rounded,
                  onTap: () => _run(
                    context,
                    () => repo.sendRequest(me, u.uid),
                    done: 'Request sent to ${u.name}',
                  ),
                );
            }
            return _PersonTile(user: u, trailing: action);
          },
        );
      },
    );
  }
}

// ---------------------------------------------------------------- widgets
class _PersonTile extends StatelessWidget {
  final AppUser user;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  const _PersonTile({
    required this.user,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final sub =
        subtitle ??
        (user.online ? 'Online' : user.email);
    return ListCard(child: ListTile(
      onTap: onTap,
      contentPadding: EdgeInsets.symmetric(
        horizontal: context.sw(16),
        vertical: context.sh(2),
      ),
      leading: Stack(
        clipBehavior: Clip.none,
        children: [
          Avatar(name: user.name, photoUrl: user.photoUrl, size: 48),
          if (user.online)
            Positioned(
              right: -1,
              bottom: -1,
              child: Container(
                width: context.sw(13),
                height: context.sw(13),
                decoration: BoxDecoration(
                  color: AppColors.accent,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.surface, width: 2),
                ),
              ),
            ),
        ],
      ),
      title: AppText(
        user.name,
        size: 15,
        weight: FontWeight.w600,
        color: AppColors.text,
        maxLines: 1,
      ),
      subtitle: AppText(
        sub,
        size: 12,
        color: subtitle == null && user.online
            ? AppColors.accent
            : AppColors.textSecondary,
        maxLines: 1,
      ),
      trailing: trailing,
    ));
  }
}

class _MiniIcon extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  const _MiniIcon({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    visualDensity: VisualDensity.compact,
    icon: Icon(icon, color: AppColors.primary),
    onPressed: onTap,
  );
}

class _PillButton extends StatelessWidget {
  final String label;
  final bool filled;
  final IconData? icon;
  final VoidCallback onTap;
  const _PillButton({
    required this.label,
    required this.onTap,
    this.filled = false,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final fg = filled ? Colors.white : AppColors.text;
    return Material(
      color: filled ? AppColors.primary : AppColors.field,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: context.sw(12),
            vertical: context.sh(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: fg),
                const SizedBox(width: 4),
              ],
              AppText(label, size: 12, weight: FontWeight.w600, color: fg),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      context.sw(16),
      context.sh(14),
      context.sw(16),
      context.sh(4),
    ),
    child: AppText(
      text,
      size: 12,
      weight: FontWeight.w700,
      color: AppColors.textSecondary,
      letterSpacing: 0.3,
    ),
  );
}

Future<bool> _confirm(
  BuildContext context,
  String title,
  String message,
  String action,
) => showAppConfirm(
  context,
  title: title,
  message: message,
  confirmLabel: action,
  icon: Icons.person_remove_outlined,
  danger: true,
);
