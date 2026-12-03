import 'package:connectingapp/const/app_dialog.dart';
import 'package:connectingapp/const/color_constant.dart';
import 'package:connectingapp/const/common_text_widget.dart';
import 'package:connectingapp/const/gradient_header.dart';
import 'package:connectingapp/const/loading_overlay.dart';
import 'package:connectingapp/const/size_constant.dart';
import 'package:connectingapp/core/providers.dart';
import 'package:connectingapp/features/chat/call_launcher.dart';
import 'package:connectingapp/features/chat/call_provider.dart';
import 'package:connectingapp/features/chat/chat_provider.dart';
import 'package:connectingapp/features/chat/chat_widget.dart';
import 'package:connectingapp/features/chat/group_call_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class _MissedOnlyNotifier extends Notifier<bool> {
  @override
  bool build() => false;
  void set(bool v) => state = v;
}

final callsMissedOnlyProvider = NotifierProvider<_MissedOnlyNotifier, bool>(
  _MissedOnlyNotifier.new,
);

bool _isMissed(CallInfo call, String me) {
  final outgoing = call.isOutgoing(me);
  return call.isGroup
      ? (!outgoing && !call.everJoined.contains(me))
      : (!outgoing && (call.status == 'missed' || call.status == 'ringing'));
}

class CallsScreen extends ConsumerWidget {
  const CallsScreen({super.key});

  Future<void> _clear(BuildContext context, WidgetRef ref, String me) async {
    final calls = ref.read(visibleCallsProvider).asData?.value ?? [];
    if (calls.isEmpty) return;
    final ok = await showAppConfirm(
      context,
      title: 'Clear call history?',
      message: 'Your call log will be emptied. This cannot be undone.',
      confirmLabel: 'Clear',
      icon: Icons.delete_sweep_outlined,
      danger: true,
    );
    if (!ok || !context.mounted) return;
    final cleared = await runWithLoading(
      context,
      'Clearing call history…',
      () => clearCallHistory(ref.read(firestoreProvider), me, calls),
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          cleared ? 'Call history cleared' : 'Could not clear call history',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(uidProvider) ?? '';
    final async = ref.watch(visibleCallsProvider);
    final missedOnly = ref.watch(callsMissedOnlyProvider);
    final all = async.asData?.value ?? const <CallInfo>[];
    final missedCount = all.where((c) => _isMissed(c, me)).length;

    return Column(
      children: [
        TabHeader(
          title: 'Calls',
          subtitle: all.isEmpty
              ? 'Voice and video'
              : missedCount > 0
              ? '$missedCount missed'
              : '${all.length} recent call${all.length == 1 ? '' : 's'}',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              HeaderIconButton(
                tooltip: 'New group call',
                icon: Icons.group_add_outlined,
                onPressed: () => showGroupCallPicker(context, ref),
              ),
              HeaderIconButton(
                tooltip: 'Clear call history',
                icon: Icons.delete_sweep_outlined,
                onPressed: () => _clear(context, ref, me),
              ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            context.sw(16),
            context.sh(12),
            context.sw(16),
            0,
          ),
          child: Row(
            children: [
              _FilterChip(
                label: 'All',
                selected: !missedOnly,
                onTap: () => ref.read(callsMissedOnlyProvider.notifier).set(false),
              ),
              SizedBox(width: context.sw(8)),
              _FilterChip(
                label: missedCount > 0 ? 'Missed ($missedCount)' : 'Missed',
                selected: missedOnly,
                onTap: () => ref.read(callsMissedOnlyProvider.notifier).set(true),
              ),
            ],
          ),
        ),
        Expanded(
          child: async.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => Center(
              child: AppText(
                'Could not load calls',
                size: 14,
                color: AppColors.textSecondary,
              ),
            ),
            data: (calls) {
              final shown = missedOnly
                  ? calls.where((c) => _isMissed(c, me)).toList()
                  : calls;
              if (shown.isEmpty) {
                return EmptyState(
                  icon: missedOnly ? Icons.call_missed_rounded : Icons.call_outlined,
                  title: missedOnly ? 'No missed calls' : 'No calls yet',
                  hint: missedOnly
                      ? 'Calls you did not answer will show up here.'
                      : 'Voice and video calls you make or receive appear here.',
                );
              }
              return ListView.separated(
                padding: EdgeInsets.fromLTRB(
                  context.sw(12),
                  context.sh(12),
                  context.sw(12),
                  context.sh(8),
                ),
                itemCount: shown.length,
                separatorBuilder: (_, __) => const SizedBox.shrink(),
                itemBuilder: (context, i) => _CallTile(call: shown[i], me: me),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primary : AppColors.surface,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? AppColors.primary : AppColors.outline,
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: context.sw(16),
            vertical: context.sh(7),
          ),
          child: AppText(
            label,
            size: 13,
            weight: FontWeight.w600,
            color: selected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _CallTile extends ConsumerWidget {
  final CallInfo call;
  final String me;
  const _CallTile({required this.call, required this.me});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final outgoing = call.isOutgoing(me);
    final missed = _isMissed(call, me);
    final name = call.otherName(me);

    final icon = outgoing
        ? Icons.call_made_rounded
        : (missed ? Icons.call_missed_rounded : Icons.call_received_rounded);
    final color = missed ? AppColors.danger : AppColors.accent;

    final detail = StringBuffer(call.video ? 'Video' : 'Voice');
    if (call.duration > 0) detail.write(' · ${formatDuration(call.duration)}');
    if (call.status == 'declined') detail.write(' · Declined');
    if (call.status == 'missed') detail.write(' · Missed');

    return ListCard(child: ListTile(
      contentPadding: EdgeInsets.symmetric(
        horizontal: context.sw(16),
        vertical: context.sh(2),
      ),
      leading: call.isGroup
          ? CircleAvatar(
              radius: context.sw(24),
              backgroundColor: AppColors.primary.withValues(alpha: 0.12),
              child: const Icon(Icons.groups_rounded, color: AppColors.primary),
            )
          : Avatar(name: name, size: 48),
      title: AppText(
        name,
        size: 15,
        weight: FontWeight.w600,
        color: missed ? AppColors.danger : AppColors.text,
        maxLines: 1,
      ),
      subtitle: Row(
        children: [
          Icon(icon, size: 14, color: color),
          SizedBox(width: context.sw(4)),
          Flexible(
            child: AppText(
              '$detail',
              size: 12,
              color: AppColors.textSecondary,
              maxLines: 1,
            ),
          ),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (call.createdAt != null)
            AppText(
              formatChatTime(call.createdAt!),
              size: 11,
              color: AppColors.textSecondary,
            ),
          IconButton(
            icon: Icon(
              call.video ? Icons.videocam_outlined : Icons.call_outlined,
              color: AppColors.primary,
            ),
            onPressed: () {
              if (call.isGroup) {
                startGroupCallWith(
                  context,
                  ref,
                  invitees: {
                    for (final e in call.memberNames.entries)
                      if (e.key != me) e.key: e.value,
                  },
                  video: call.video,
                );
                return;
              }
              final otherUid = call.otherUid(me);
              startCall(
                context,
                ref,
                chat: Chat(
                  id: chatIdFor(me, otherUid),
                  otherUid: otherUid,
                  name: name,
                ),
                video: call.video,
              );
            },
          ),
        ],
      ),
    ));
  }
}
