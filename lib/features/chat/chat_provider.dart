import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectingapp/core/providers.dart';
import 'package:connectingapp/core/user_repository.dart';
import 'package:connectingapp/core/image_codec.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// ---------------- Time helpers ----------------
String formatHm(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

String formatChatTime(DateTime t) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(t.year, t.month, t.day);
  final diff = today.difference(day).inDays;
  if (diff <= 0) return formatHm(t);
  if (diff == 1) return 'Yesterday';
  if (diff < 7) {
    return const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][t.weekday - 1];
  }
  return '${t.day.toString().padLeft(2, '0')}/${t.month.toString().padLeft(2, '0')}/${t.year % 100}';
}

/// Same id for both participants.
String chatIdFor(String a, String b) {
  final l = [a, b]..sort();
  return l.join('_');
}

// ---------------- Models ----------------
class Chat {
  final String id;
  final String otherUid;
  final String name;
  final String? photoUrl;
  final String lastMessage;
  final DateTime? lastMessageAt;
  final int unread;

  const Chat({
    required this.id,
    required this.otherUid,
    required this.name,
    this.photoUrl,
    this.lastMessage = '',
    this.lastMessageAt,
    this.unread = 0,
  });

  String get initials => initialsOf(name);
  String get time => lastMessageAt == null ? '' : formatChatTime(lastMessageAt!);

  /// A (possibly not-yet-existing) conversation with [u].
  factory Chat.forUser(String me, AppUser u) => Chat(
    id: chatIdFor(me, u.uid),
    otherUid: u.uid,
    name: u.name,
    photoUrl: u.photoUrl,
  );
}

class Message {
  final String id;
  final String senderId;
  final String text;
  final bool mine;
  final DateTime time;
  final String type; // text | image | call
  final String? imageUrl;
  final bool video; // for call logs

  const Message({
    required this.id,
    required this.senderId,
    required this.text,
    required this.mine,
    required this.time,
    this.type = 'text',
    this.imageUrl,
    this.video = false,
  });

  bool get isCall => type == 'call';
  bool get isImage => type == 'image';
}

/// A chat document before it is joined with the other user's profile.
class ChatRaw {
  final String id;
  final String otherUid;
  final String lastMessage;
  final DateTime? lastMessageAt;
  final int unread;
  const ChatRaw({
    required this.id,
    required this.otherUid,
    required this.lastMessage,
    required this.lastMessageAt,
    required this.unread,
  });
}

// ---------------- Repository ----------------
class ChatRepository {
  ChatRepository(this._db);
  final FirebaseFirestore _db;

  Stream<List<ChatRaw>> chatsFor(String uid) {
    return _db
        .collection('chats')
        .where('members', arrayContains: uid)
        .snapshots()
        .map((q) {
          return q.docs.map((d) {
            final m = d.data();
            final members = List<String>.from(m['members'] ?? const []);
            final other = members.firstWhere(
              (e) => e != uid,
              orElse: () => '',
            );
            final unreadMap = (m['unread'] as Map?) ?? const {};
            final lastAt = (m['lastMessageAt'] as Timestamp?)?.toDate();
            final cleared =
                ((m['clearedAt'] as Map?)?[uid] as Timestamp?)?.toDate();
            final isCleared =
                cleared != null && (lastAt == null || !lastAt.isAfter(cleared));
            return ChatRaw(
              id: d.id,
              otherUid: other,
              lastMessage: isCleared ? '' : (m['lastMessage'] as String? ?? ''),
              lastMessageAt: lastAt,
              unread: (unreadMap[uid] as num?)?.toInt() ?? 0,
            );
          }).toList();
        });
  }

  /// Oldest first, newest last. Messages before the user's "clear chat"
  /// time are hidden (clearing is per user, the other person keeps theirs).
  Stream<List<Message>> messages(String chatId, String me) {
    final chatRef = _db.collection('chats').doc(chatId);
    final query = chatRef
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .limit(100);

    late final StreamController<List<Message>> ctrl;
    StreamSubscription<dynamic>? chatSub;
    StreamSubscription<dynamic>? msgSub;
    DateTime? cleared;
    var all = <Message>[];
    var loaded = false;

    void emit() {
      if (!loaded || ctrl.isClosed) return;
      ctrl.add(
        all.where((m) => cleared == null || m.time.isAfter(cleared!)).toList(),
      );
    }

    ctrl = StreamController<List<Message>>(
      onListen: () {
        chatSub = chatRef.snapshots().listen((s) {
          cleared = ((s.data()?['clearedAt'] as Map?)?[me] as Timestamp?)
              ?.toDate();
          emit();
        }, onError: (_) {});
        msgSub = query.snapshots().listen((q) {
          final list = q.docs.map((d) {
            final m = d.data();
            return Message(
              id: d.id,
              senderId: m['senderId'] as String? ?? '',
              text: m['text'] as String? ?? '',
              mine: m['senderId'] == me,
              time: (m['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
              type: m['type'] as String? ?? 'text',
              imageUrl: m['imageUrl'] as String?,
              video: m['video'] as bool? ?? false,
            );
          }).toList();
          all = list.reversed.toList();
          loaded = true;
          emit();
        }, onError: ctrl.addError);
      },
      onCancel: () async {
        await chatSub?.cancel();
        await msgSub?.cancel();
      },
    );
    return ctrl.stream;
  }

  /// "Clear chat" for this user only.
  Future<void> clearHistory(String chatId, String me) {
    return _db.collection('chats').doc(chatId).update({
      'clearedAt.$me': FieldValue.serverTimestamp(),
      'unread.$me': 0,
    });
  }

  Future<void> sendText(String chatId, String me, String other, String text) {
    final t = text.trim();
    if (t.isEmpty) return Future.value();
    return _write(chatId, me, other, type: 'text', text: t, preview: t);
  }

  Future<void> sendImage(
    String chatId,
    String me,
    String other,
    File file,
  ) async {
    final url = await fileToDataUri(file);
    await _write(
      chatId,
      me,
      other,
      type: 'image',
      imageUrl: url,
      preview: '📷 Photo',
    );
  }

  /// Written by the caller when a call ends (shows as a banner in the chat).
  Future<void> addCallLog(
    String chatId,
    String me,
    String other,
    String text,
    bool video,
  ) {
    return _write(
      chatId,
      me,
      other,
      type: 'call',
      text: text,
      video: video,
      preview: video ? '📹 $text' : '📞 $text',
      bumpUnread: false,
    );
  }

  Future<void> markRead(String chatId, String me) async {
    try {
      await _db.collection('chats').doc(chatId).update({'unread.$me': 0});
    } catch (_) {
      // chat does not exist yet (nothing sent) - nothing to mark
    }
  }

  Future<void> _write(
    String chatId,
    String me,
    String other, {
    required String type,
    String text = '',
    String? imageUrl,
    bool video = false,
    required String preview,
    bool bumpUnread = true,
  }) {
    final chatRef = _db.collection('chats').doc(chatId);
    final msgRef = chatRef.collection('messages').doc();
    final batch = _db.batch();
    batch.set(msgRef, {
      'senderId': me,
      'text': text,
      'type': type,
      'imageUrl': imageUrl,
      'video': video,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.set(chatRef, {
      'members': [me, other],
      'lastMessage': preview,
      'lastMessageAt': FieldValue.serverTimestamp(),
      'lastSenderId': me,
      if (bumpUnread)
        'unread': {other: FieldValue.increment(1)},
    }, SetOptions(merge: true));
    return batch.commit();
  }
}

// ---------------- Providers ----------------
final chatRepositoryProvider = Provider<ChatRepository>(
  (ref) => ChatRepository(ref.watch(firestoreProvider)),
);

// Bottom navigation index
class NavIndexNotifier extends Notifier<int> {
  @override
  int build() => 0;
  void set(int i) => state = i;
}

final navIndexProvider = NotifierProvider<NavIndexNotifier, int>(
  NavIndexNotifier.new,
);

// Search text for the chat list
class ChatSearchNotifier extends Notifier<String> {
  @override
  String build() => '';
  void set(String v) => state = v;
}

final chatSearchProvider = NotifierProvider<ChatSearchNotifier, String>(
  ChatSearchNotifier.new,
);

final rawChatsProvider = StreamProvider<List<ChatRaw>>((ref) {
  final uid = ref.watch(uidProvider);
  if (uid == null) return const Stream<List<ChatRaw>>.empty();
  return ref.watch(chatRepositoryProvider).chatsFor(uid);
});

/// Chats joined with the other user's profile, filtered by search and
/// sorted newest first.
final chatListProvider = Provider<List<Chat>>((ref) {
  final raws = ref.watch(rawChatsProvider).asData?.value ?? const <ChatRaw>[];
  final users = {
    for (final u in ref.watch(allUsersProvider).asData?.value ?? const <AppUser>[])
      u.uid: u,
  };
  final q = ref.watch(chatSearchProvider).trim().toLowerCase();

  final list = raws
      .map((r) {
        final u = users[r.otherUid];
        return Chat(
          id: r.id,
          otherUid: r.otherUid,
          name: u?.name ?? 'Unknown',
          photoUrl: u?.photoUrl,
          lastMessage: r.lastMessage,
          lastMessageAt: r.lastMessageAt,
          unread: r.unread,
        );
      })
      .where((c) => q.isEmpty || c.name.toLowerCase().contains(q))
      .toList();

  final now = DateTime.now();
  list.sort(
    (a, b) => (b.lastMessageAt ?? now).compareTo(a.lastMessageAt ?? now),
  );
  return list;
});

final messagesProvider = StreamProvider.autoDispose.family<List<Message>, String>(
  (ref, chatId) {
    final uid = ref.watch(uidProvider);
    if (uid == null) return const Stream<List<Message>>.empty();
    return ref.watch(chatRepositoryProvider).messages(chatId, uid);
  },
);
