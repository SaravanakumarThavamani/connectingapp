import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectingapp/core/providers.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:connectingapp/core/image_codec.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// ---------------- Avatar helpers ----------------
const _palette = <List<Color>>[
  [Color(0xFFCECBF6), Color(0xFF3C3489)],
  [Color(0xFF9FE1CB), Color(0xFF085041)],
  [Color(0xFFF5C4B3), Color(0xFF712B13)],
  [Color(0xFFF4C0D1), Color(0xFF72243E)],
  [Color(0xFFB5D4F4), Color(0xFF0C447C)],
  [Color(0xFFFAC775), Color(0xFF633806)],
];

/// Deterministic [background, foreground] colours for a name/uid.
List<Color> avatarColors(String key) {
  var sum = 0;
  for (final c in key.codeUnits) {
    sum += c;
  }
  return _palette[sum % _palette.length];
}

String initialsOf(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty);
  if (parts.isEmpty) return '?';
  final list = parts.toList();
  if (list.length == 1) return list.first.substring(0, 1).toUpperCase();
  return (list.first.substring(0, 1) + list[1].substring(0, 1)).toUpperCase();
}

// ---------------- Model ----------------
class AppUser {
  final String uid;
  final String name;
  final String email;
  final String bio;
  final String location;
  final DateTime? birthday;
  final String? photoUrl;
  final bool online;
  final DateTime? lastSeen;
  final DateTime? createdAt;

  const AppUser({
    required this.uid,
    required this.name,
    this.email = '',
    this.bio = '',
    this.location = '',
    this.birthday,
    this.photoUrl,
    this.online = false,
    this.lastSeen,
    this.createdAt,
  });

  String get initials => initialsOf(name);

  factory AppUser.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return AppUser(
      uid: d.id,
      name: (m['name'] as String?)?.trim().isNotEmpty == true
          ? m['name'] as String
          : 'User',
      email: m['email'] as String? ?? '',
      bio: m['bio'] as String? ?? '',
      location: m['location'] as String? ?? '',
      birthday: (m['birthday'] as Timestamp?)?.toDate(),
      photoUrl: m['photoUrl'] as String?,
      online: m['online'] as bool? ?? false,
      lastSeen: (m['lastSeen'] as Timestamp?)?.toDate(),
      createdAt: (m['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

// ---------------- Repository ----------------
class UserRepository {
  UserRepository(this._db);
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');

  Stream<AppUser?> watchUser(String uid) => _users
      .doc(uid)
      .snapshots()
      .map((s) => s.exists ? AppUser.fromDoc(s) : null);

  Stream<List<AppUser>> watchAll() => _users.snapshots().map(
    (q) => q.docs.map(AppUser.fromDoc).toList(),
  );

  /// Creates users/{uid} if it does not exist yet (safety net for any
  /// sign-in path).
  Future<void> ensureProfile(User u, {String? name}) async {
    final ref = _users.doc(u.uid);
    final snap = await ref.get();
    if (snap.exists) return;
    await ref.set({
      'uid': u.uid,
      'name': (name ?? u.displayName ?? u.phoneNumber ?? 'User').trim(),
      'email': u.email ?? '',
      'bio': '',
      'location': '',
      'photoUrl': u.photoURL,
      'online': true,
      'lastSeen': FieldValue.serverTimestamp(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> setOnline(String uid, bool online) => _users.doc(uid).set({
    'online': online,
    'lastSeen': FieldValue.serverTimestamp(),
  }, SetOptions(merge: true));

  Future<void> updateProfile(
    String uid, {
    String? name,
    String? bio,
    String? location,
    DateTime? birthday,
  }) => _users.doc(uid).set({
    if (name != null) 'name': name.trim(),
    if (bio != null) 'bio': bio.trim(),
    if (location != null) 'location': location.trim(),
    if (birthday != null) 'birthday': Timestamp.fromDate(birthday),
  }, SetOptions(merge: true));

  Future<void> clearBirthday(String uid) =>
      _users.doc(uid).update({'birthday': FieldValue.delete()});

  Future<void> removeAvatar(String uid) =>
      _users.doc(uid).update({'photoUrl': FieldValue.delete()});

  Future<void> uploadAvatar(String uid, File file) async {
    final data = await fileToDataUri(file);
    await _users.doc(uid).set({'photoUrl': data}, SetOptions(merge: true));
  }
}

// ---------------- Providers ----------------
final userRepositoryProvider = Provider<UserRepository>(
  (ref) => UserRepository(ref.watch(firestoreProvider)),
);

/// Every user (used for contacts + resolving chat names/photos).
/// Fine for small apps; paginate / index by search for large user bases.
final allUsersProvider = StreamProvider<List<AppUser>>((ref) {
  final uid = ref.watch(uidProvider);
  if (uid == null) return const Stream<List<AppUser>>.empty();
  return ref.watch(userRepositoryProvider).watchAll();
});

final userProvider = StreamProvider.autoDispose.family<AppUser?, String>((
  ref,
  uid,
) {
  if (ref.watch(uidProvider) == null) return const Stream<AppUser?>.empty();
  return ref.watch(userRepositoryProvider).watchUser(uid);
});

final currentUserProvider = Provider<AppUser?>((ref) {
  final uid = ref.watch(uidProvider);
  if (uid == null) return null;
  return ref.watch(userProvider(uid)).asData?.value;
});
