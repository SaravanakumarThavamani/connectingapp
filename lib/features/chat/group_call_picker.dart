import 'package:connectingapp/const/app_dialog.dart';
import 'package:connectingapp/const/color_constant.dart';
import 'package:connectingapp/const/common_text_widget.dart';
import 'package:connectingapp/const/size_constant.dart';
import 'package:connectingapp/core/friend_repository.dart';
import 'package:connectingapp/core/user_repository.dart';
import 'package:connectingapp/features/chat/call_provider.dart';
import 'package:connectingapp/features/chat/chat_widget.dart';
import 'package:connectingapp/features/chat/group_call_provider.dart';
import 'package:connectingapp/features/chat/group_call_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void _alert(BuildContext context, String title, String msg, {IconData? icon}) {
  if (!context.mounted) return;
  showAppAlert(
    context,
    title: title,
    message: msg,
    icon: icon ?? Icons.info_outline_rounded,
  );
}

void _toast(BuildContext context, String msg) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

/// Starts a group call with [invitees] (uid -> name) and opens the screen.
void startGroupCallWith(
  BuildContext context,
  WidgetRef ref, {
  required Map<String, String> invitees,
  required bool video,
}) {
  if (ref.read(callProvider).phase != CallPhase.idle ||
      ref.read(groupCallProvider).phase != CallPhase.idle) {
    _alert(
      context,
      'You are already in a call',
      'Finish or end your current call before starting a group call.',
      icon: Icons.phone_in_talk_outlined,
    );
    return;
  }
  if (invitees.length + 1 > kMaxGroupMembers) {
    _alert(
      context,
      'Too many people',
      'Group calls support up to $kMaxGroupMembers people, including you.',
      icon: Icons.groups_outlined,
    );
    return;
  }
  ref
      .read(groupCallProvider.notifier)
      .startOutgoing(invitees: invitees, video: video);
  openGroupCallScreen(context);
}

MaterialPageRoute<void> groupCallRoute() => MaterialPageRoute<void>(
  fullscreenDialog: true,
  builder: (_) => const GroupCallScreen(),
);

void openGroupCallScreen(BuildContext context, {bool replace = false}) {
  if (replace) {
    Navigator.pushReplacement(context, groupCallRoute());
  } else {
    Navigator.push(context, groupCallRoute());
  }
}

// =====================================================================
// Picker state (Riverpod, no setState)
// =====================================================================
class _PickedNotifier extends Notifier<Map<String, String>> {
  @override
  Map<String, String> build() => {};

  void toggle(String uid, String name, int max) {
    final next = Map<String, String>.of(state);
    if (next.containsKey(uid)) {
      next.remove(uid);
    } else if (next.length < max) {
      next[uid] = name;
    }
    state = next;
  }
}

final _pickedProvider =
    NotifierProvider.autoDispose<_PickedNotifier, Map<String, String>>(
      _PickedNotifier.new,
    );

class _SearchNotifier extends Notifier<String> {
  @override
  String build() => '';
  void set(String v) => state = v;
}

final _searchProvider = NotifierProvider.autoDispose<_SearchNotifier, String>(
  _SearchNotifier.new,
);

// =====================================================================
// Entry points
// =====================================================================

/// Bottom sheet: pick friends, then start a voice or video group call.
Future<void> showGroupCallPicker(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetCtx) => _PickerSheet(
      title: 'New group call',
      exclude: const {},
      maxPick: kMaxGroupMembers - 1,
      minPick: 2,
      minHint: 'Pick at least 2 friends',
      onStart: (picked, video) {
        Navigator.pop(sheetCtx);
        startGroupCallWith(context, ref, invitees: picked, video: video);
      },
    ),
  );
}

/// During a group call: add more friends to the ongoing call.
Future<void> showAddPeoplePicker(BuildContext context, WidgetRef ref) {
  final s = ref.read(groupCallProvider);
  final active = <String>{
    for (final uid in s.names.keys)
      if (!s.left.contains(uid) && !s.declined.contains(uid)) uid,
  };
  final room = kMaxGroupMembers - 1 - active.length;
  if (room <= 0) {
    _alert(
      context,
      'This call is full',
      'A group call can have up to $kMaxGroupMembers people. Ask someone to leave before adding more.',
      icon: Icons.groups_outlined,
    );
    return Future<void>.value();
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetCtx) => _PickerSheet(
      title: 'Add people to the call',
      exclude: active,
      maxPick: room,
      minPick: 1,
      minHint: 'Pick a friend to add',
      addLabel: 'Add to call',
      onAdd: (picked) async {
        Navigator.pop(sheetCtx);
        final ok = await ref.read(groupCallProvider.notifier).addPeople(picked);
        if (ok) {
          _toast(
            context,
            picked.length == 1
                ? 'Calling ${picked.values.first}…'
                : 'Calling ${picked.length} people…',
          );
        } else {
          _alert(
            context,
            'Could not add people',
            'Something went wrong while adding them to the call. Please try again.',
            icon: Icons.error_outline_rounded,
          );
        }
      },
    ),
  );
}

/// During a 1-to-1 call: add friends. The call becomes a group call that
/// includes the person you were already talking to.
Future<void> addPeopleToOneToOne(BuildContext context, WidgetRef ref) {
  final callN = ref.read(callProvider.notifier);
  final other = callN.otherUid;
  if (other == null) return Future<void>.value();
  final nav = Navigator.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetCtx) => _PickerSheet(
      title: 'Add people to the call',
      exclude: {other},
      maxPick: kMaxGroupMembers - 2,
      minPick: 1,
      minHint: 'Pick a friend to add',
      addLabel: 'Add to call',
      onAdd: (picked) async {
        Navigator.pop(sheetCtx);
        final video = ref.read(callProvider).video;
        final secs = ref.read(callProvider).seconds;
        final callId = callN.lastCallId;
        final otherName = callN.otherName;
        await callN.endForTransfer(); // frees the mic for the group call
        ref
            .read(groupCallProvider.notifier)
            .startOutgoing(
              invitees: {other: otherName, ...picked},
              video: video,
              transferFrom: callId,
              transferSeconds: secs,
            );
        nav.pushReplacement(groupCallRoute());
      },
    ),
  );
}

// =====================================================================
// Sheet
// =====================================================================
class _PickerSheet extends ConsumerWidget {
  final String title;
  final Set<String> exclude;
  final int maxPick;
  final int minPick;
  final String minHint;
  final String addLabel;
  final void Function(Map<String, String> picked, bool video)? onStart;
  final void Function(Map<String, String> picked)? onAdd;

  const _PickerSheet({
    required this.title,
    required this.exclude,
    required this.maxPick,
    required this.minPick,
    required this.minHint,
    this.addLabel = 'Add',
    this.onStart,
    this.onAdd,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final friendIds = ref.watch(friendIdsProvider);
    final picked = ref.watch(_pickedProvider);
    final q = ref.watch(_searchProvider).trim().toLowerCase();
    final users =
        (ref.watch(allUsersProvider).asData?.value ?? const <AppUser>[])
            .where(
              (u) =>
                  friendIds.contains(u.uid) &&
                  !exclude.contains(u.uid) &&
                  (q.isEmpty || u.name.toLowerCase().contains(q)),
            )
            .toList()
          ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final canGo = picked.length >= minPick;
    final notifier = ref.read(_pickedProvider.notifier);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.8,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  context.sw(20),
                  0,
                  context.sw(20),
                  context.sh(8),
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText(
                        title,
                        size: 18,
                        weight: FontWeight.w800,
                        color: AppColors.text,
                      ),
                      SizedBox(height: context.sh(2)),
                      AppText(
                        '${picked.length} of $maxPick selected',
                        size: 13,
                        color: AppColors.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: context.sw(16)),
                child: TextField(
                  onChanged: ref.read(_searchProvider.notifier).set,
                  decoration: InputDecoration(
                    hintText: 'Search friends',
                    prefixIcon: const Icon(Icons.search_rounded),
                    isDense: true,
                    filled: true,
                    fillColor: AppColors.field,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(context.sw(14)),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(context.sw(14)),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              if (picked.isNotEmpty)
                SizedBox(
                  height: context.sh(78),
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.symmetric(
                      horizontal: context.sw(16),
                      vertical: context.sh(10),
                    ),
                    children: [
                      for (final e in picked.entries)
                        Padding(
                          padding: EdgeInsets.only(right: context.sw(12)),
                          child: GestureDetector(
                            onTap: () => notifier.toggle(e.key, e.value, maxPick),
                            child: Column(
                              children: [
                                Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    Avatar(name: e.value, size: 40),
                                    const Positioned(
                                      right: -4,
                                      top: -4,
                                      child: CircleAvatar(
                                        radius: 9,
                                        backgroundColor: AppColors.text,
                                        child: Icon(
                                          Icons.close_rounded,
                                          size: 12,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                SizedBox(height: context.sh(4)),
                                SizedBox(
                                  width: context.sw(52),
                                  child: AppText(
                                    e.value.split(' ').first,
                                    size: 11,
                                    color: AppColors.textSecondary,
                                    maxLines: 1,
                                    align: TextAlign.center,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              Flexible(
                child: users.isEmpty
                    ? Padding(
                        padding: EdgeInsets.all(context.sw(24)),
                        child: const AppText(
                          'No friends to show. Add friends from the People tab.',
                          size: 14,
                          color: AppColors.textSecondary,
                          align: TextAlign.center,
                        ),
                      )
                    : ListView(
                        shrinkWrap: true,
                        children: [
                          for (final u in users)
                            CheckboxListTile(
                              value: picked.containsKey(u.uid),
                              activeColor: AppColors.primary,
                              controlAffinity: ListTileControlAffinity.trailing,
                              secondary: Avatar(
                                name: u.name,
                                photoUrl: u.photoUrl,
                                size: 42,
                              ),
                              title: Text(
                                u.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                u.online ? 'Online' : u.email,
                                style: TextStyle(
                                  color: u.online
                                      ? AppColors.accent
                                      : AppColors.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                              onChanged: (_) =>
                                  notifier.toggle(u.uid, u.name, maxPick),
                            ),
                        ],
                      ),
              ),
              Padding(
                padding: EdgeInsets.all(context.sw(16)),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!canGo)
                      Padding(
                        padding: EdgeInsets.only(bottom: context.sh(8)),
                        child: AppText(
                          minHint,
                          size: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    if (onStart != null)
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: canGo
                                  ? () => onStart!(Map.of(picked), false)
                                  : null,
                              icon: const Icon(Icons.call_rounded),
                              label: const Text('Voice'),
                            ),
                          ),
                          SizedBox(width: context.sw(12)),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: canGo
                                  ? () => onStart!(Map.of(picked), true)
                                  : null,
                              icon: const Icon(Icons.videocam_rounded),
                              label: const Text('Video'),
                            ),
                          ),
                        ],
                      )
                    else
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: canGo ? () => onAdd!(Map.of(picked)) : null,
                          icon: const Icon(Icons.person_add_alt_1_rounded),
                          label: Text(addLabel),
                        ),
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
}
