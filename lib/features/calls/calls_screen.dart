import 'package:connectingapp/const/color_constant.dart';
import 'package:connectingapp/const/common_text_widget.dart';
import 'package:connectingapp/const/gradient_header.dart';
import 'package:connectingapp/const/size_constant.dart';
import 'package:connectingapp/core/providers.dart';
import 'package:connectingapp/features/chat/call_launcher.dart';
import 'package:connectingapp/features/chat/call_provider.dart';
import 'package:connectingapp/features/chat/chat_provider.dart';
import 'package:connectingapp/features/chat/chat_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class CallsScreen extends ConsumerWidget {
  const CallsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(uidProvider) ?? '';
    final async = ref.watch(visibleCallsProvider);

    return Column(
      children: [
        TabHeader(
          title: 'Calls',
          trailing: IconButton(
            tooltip: 'Clear call history',
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: () async {
              final calls = ref.read(visibleCallsProvider).asData?.value ?? [];
              if (calls.isEmpty) return;
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Clear call history?'),
                  content: const Text('Your call log will be emptied.'),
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
              if (ok == true) {
                await clearCallHistory(ref.read(firestoreProvider), me, calls);
              }
            },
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
              // hide calls that never really started because of an error
              if (calls.isEmpty) {
                return const EmptyState(
                  icon: Icons.call_outlined,
                  title: 'No calls yet',
                  hint: 'Voice and video calls you make or receive appear here.',
                );
              }
              return ColoredBox(
                color: AppColors.surface,
                child: ListView.separated(
                  padding: EdgeInsets.symmetric(vertical: context.sh(4)),
                  itemCount: calls.length,
                  separatorBuilder: (_, __) =>
                      Divider(indent: context.sw(80), endIndent: context.sw(16)),
                  itemBuilder: (context, i) =>
                      _CallTile(call: calls[i], me: me),
                ),
              );
            },
          ),
        ),
      ],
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
    final missed =
        !outgoing && (call.status == 'missed' || call.status == 'ringing');
    final name = call.otherName(me);

    final icon = outgoing
        ? Icons.call_made_rounded
        : (missed ? Icons.call_missed_rounded : Icons.call_received_rounded);
    final color = missed ? AppColors.danger : AppColors.accent;

    final detail = StringBuffer(call.video ? 'Video' : 'Voice');
    if (call.duration > 0) detail.write(' · ${formatDuration(call.duration)}');
    if (call.status == 'declined') detail.write(' · Declined');
    if (call.status == 'missed') detail.write(' · Missed');

    return ListTile(
      contentPadding: EdgeInsets.symmetric(
        horizontal: context.sw(16),
        vertical: context.sh(2),
      ),
      leading: Avatar(name: name, size: 48),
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
    );
  }
}
