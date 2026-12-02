import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectingapp/core/providers.dart';
import 'package:connectingapp/features/chat/chat_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Where two users stand with each other.
enum FriendStatus { none, requestSent, requestReceived, friends }

// ignore: unintended_html_in_doc_comment
/// friendships/{pairId} - pairId is the same sorted "<uidA>_<uidB>" as chatId.
class Friendship {
  final String id;
  final List<String> members;
  final String requesterId;
  final bool accepted;

  const Friendship({
    required this.id,
    required this.members,
    required this.requesterId,
    required this.accepted,
  });

  factory Friendship.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return Friendship(
      id: d.id,
      members: List<String>.from(m['members'] ?? const []),
      requesterId: m['requesterId'] as String? ?? '',
      accepted: m['status'] == 'accepted',
    );
  }

  String otherUid(String me) =>
      members.firstWhere((u) => u != me, orElse: () => '');

  FriendStatus statusFor(String me) {
    if (accepted) return FriendStatus.friends;
    return requesterId == me
        ? FriendStatus.requestSent
        : FriendStatus.requestReceived;
  }
}

class FriendRepository {
  FriendRepository(this._db);
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('friendships');

  Stream<List<Friendship>> watch(String uid) => _col
      .where('members', arrayContains: uid)
      .snapshots()
      .map((q) => q.docs.map(Friendship.fromDoc).toList());

  Future<void> sendRequest(String me, String other) =>
      _col.doc(chatIdFor(me, other)).set({
        'members': [me, other]..sort(),
        'requesterId': me,
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });

  Future<void> accept(String id) => _col.doc(id).update({
    'status': 'accepted',
    'updatedAt': FieldValue.serverTimestamp(),
  });

  /// Decline, cancel a sent request, or unfriend - all remove the document.
  Future<void> remove(String id) => _col.doc(id).delete();
}

final friendRepositoryProvider = Provider<FriendRepository>(
  (ref) => FriendRepository(ref.watch(firestoreProvider)),
);

final friendshipsProvider = StreamProvider<List<Friendship>>((ref) {
  final uid = ref.watch(uidProvider);
  if (uid == null) return const Stream<List<Friendship>>.empty();
  return ref.watch(friendRepositoryProvider).watch(uid);
});

/// uids of accepted friends.
final friendIdsProvider = Provider<Set<String>>((ref) {
  final me = ref.watch(uidProvider);
  final list = ref.watch(friendshipsProvider).asData?.value;
  if (me == null || list == null) return const <String>{};
  return {for (final f in list) if (f.accepted) f.otherUid(me)};
});

/// Requests other people sent to me (waiting for my answer).
final incomingRequestsProvider = Provider<List<Friendship>>((ref) {
  final me = ref.watch(uidProvider);
  final list = ref.watch(friendshipsProvider).asData?.value;
  if (me == null || list == null) return const <Friendship>[];
  return [
    for (final f in list)
      if (!f.accepted && f.requesterId != me) f,
  ];
});

/// Requests I sent that are still waiting.
final outgoingRequestsProvider = Provider<List<Friendship>>((ref) {
  final me = ref.watch(uidProvider);
  final list = ref.watch(friendshipsProvider).asData?.value;
  if (me == null || list == null) return const <Friendship>[];
  return [
    for (final f in list)
      if (!f.accepted && f.requesterId == me) f,
  ];
});

/// Friendship (any state) between me and [otherUid], or null.
final friendshipWithProvider = Provider.family<Friendship?, String>((
  ref,
  otherUid,
) {
  final me = ref.watch(uidProvider);
  final list = ref.watch(friendshipsProvider).asData?.value;
  if (me == null || list == null) return null;
  for (final f in list) {
    if (f.otherUid(me) == otherUid) return f;
  }
  return null;
});
