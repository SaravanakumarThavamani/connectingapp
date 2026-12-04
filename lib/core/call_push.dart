import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectingapp/core/firebase_options.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_callkit_incoming/entities/entities.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';

/// Runs in a background isolate when a push arrives and the app is in the
/// background or closed. Must be a top-level function.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await CallPush.handle(Map<String, dynamic>.from(message.data));
}

class CallPush {
  CallPush._();

  static StreamSubscription<dynamic>? _bgSub;

  /// Handles the data-only call pushes sent by push_worker/worker.py.
  static Future<void> handle(Map<String, dynamic> d) async {
    switch (d['type']) {
      case 'call':
        await _show(d);
      case 'call_cancel':
        final id = d['callId']?.toString();
        if (id != null && id.isNotEmpty) {
          await FlutterCallkitIncoming.endCall(id);
        }
    }
  }

  static Future<void> _show(Map<String, dynamic> d) async {
    final id = d['callId']?.toString() ?? '';
    if (id.isEmpty) return;
    final video = d['video'] == 'true';
    final isGroup = d['isGroup'] == 'true';
    final name = (d['callerName'] as String?)?.trim().isNotEmpty == true
        ? d['callerName'] as String
        : 'Incoming call';

    _listenDeclineInBackground();

    await FlutterCallkitIncoming.showCallkitIncoming(
      CallKitParams(
        id: id, // the Firestore call id
        nameCaller: isGroup && (d['groupName'] ?? '').toString().isNotEmpty
            ? d['groupName'].toString()
            : name,
        appName: 'ChatCall',
        handle: isGroup ? 'Group call' : (video ? 'Video call' : 'Voice call'),
        type: video ? 1 : 0,
        duration: 45000, // same as the in-app ring timeout
        textAccept: 'Accept',
        textDecline: 'Decline',
        missedCallNotification: const NotificationParams(
          showNotification: true,
          isShowCallback: false,
          subtitle: 'Missed call',
        ),
        extra: <String, dynamic>{
          'callId': id,
          'isGroup': isGroup,
          'video': video,
        },
        android: const AndroidParams(
          isCustomNotification: true,
          isShowLogo: false,
          ringtonePath: 'system_ringtone_default',
          backgroundColor: '#0F1B2D',
          actionColor: '#4CAF50',
          incomingCallNotificationChannelName: 'Incoming calls',
          missedCallNotificationChannelName: 'Missed calls',
        ),
      ),
    );
  }

  /// If the user taps Decline while the app is closed there is no UI to do it,
  /// so mark the call declined straight from this background isolate.
  static void _listenDeclineInBackground() {
    if (_bgSub != null) return;
    _bgSub = FlutterCallkitIncoming.onEvent.listen((event) async {
      if (event == null || event.event != Event.actionCallDecline) return;
      final body = Map<String, dynamic>.from(event.body as Map);
      final id = body['id']?.toString();
      if (id == null) return;
      await declineCall(id);
    });
  }

  /// Marks a call declined (1-to-1) or adds me to `declined` (group).
  static Future<void> declineCall(String callId, {String? uid}) async {
    try {
      final ref = FirebaseFirestore.instance.collection('calls').doc(callId);
      final snap = await ref.get();
      final m = snap.data();
      if (m == null || m['status'] != 'ringing') return;
      if (m['isGroup'] == true) {
        if (uid == null) return;
        await ref.update({
          'declined': FieldValue.arrayUnion([uid]),
        });
      } else {
        await ref.update({'status': 'declined'});
      }
    } catch (_) {}
  }
}
