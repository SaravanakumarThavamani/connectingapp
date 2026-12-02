import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectingapp/core/providers.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Registers this phone for push notifications and reports notification taps.
///
/// Notifications themselves are SENT by push_worker/worker.py (free, no Cloud
/// Functions needed). This class only stores the device token in
/// users/{uid}.fcmTokens and handles taps.
class PushService {
  PushService(this._db);
  final FirebaseFirestore _db;

  StreamSubscription<String>? _refreshSub;
  StreamSubscription<RemoteMessage>? _openSub;

  Future<void> start(
    String uid, {
    required void Function(Map<String, dynamic> data) onOpen,
  }) async {
    final fm = FirebaseMessaging.instance;
    try {
      // Shows the Android 13+ permission prompt.
      await fm.requestPermission();
      final token = await fm.getToken();
      if (token != null) await _saveToken(uid, token);
    } catch (_) {
      return; // push is optional - never block the app
    }

    await _refreshSub?.cancel();
    _refreshSub = fm.onTokenRefresh.listen((t) => _saveToken(uid, t));

    await _openSub?.cancel();
    _openSub = FirebaseMessaging.onMessageOpenedApp.listen(
      (m) => onOpen(Map<String, dynamic>.from(m.data)),
    );

    final initial = await fm.getInitialMessage(); // app opened from killed state
    if (initial != null) onOpen(Map<String, dynamic>.from(initial.data));
  }

  /// Call before signing out so this phone stops receiving the user's pushes.
  Future<void> stop(String uid) async {
    await _refreshSub?.cancel();
    await _openSub?.cancel();
    _refreshSub = null;
    _openSub = null;
    try {
      final fm = FirebaseMessaging.instance;
      final token = await fm.getToken();
      if (token != null) {
        await _db.collection('users').doc(uid).set({
          'fcmTokens': FieldValue.arrayRemove([token]),
        }, SetOptions(merge: true));
      }
      await fm.deleteToken();
    } catch (_) {}
  }

  Future<void> _saveToken(String uid, String token) =>
      _db.collection('users').doc(uid).set({
        'fcmTokens': FieldValue.arrayUnion([token]),
      }, SetOptions(merge: true));
}

final pushServiceProvider = Provider<PushService>(
  (ref) => PushService(ref.watch(firestoreProvider)),
);
