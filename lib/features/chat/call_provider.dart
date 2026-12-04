import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectingapp/core/callpush_api.dart';
import 'package:connectingapp/core/ice_servers.dart';
import 'package:connectingapp/core/providers.dart';
import 'package:connectingapp/core/user_repository.dart';
import 'package:connectingapp/features/chat/chat_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

// =====================================================================
// Call documents  (Firestore: calls/{callId})
//   callerId, calleeId, members[2], callerName, calleeName, chatId, video,
//   status: ringing | accepted | declined | ended | missed
//   offer{sdp,type}, answer{sdp,type}, createdAt, endedAt, duration
//   subcollections: callerCandidates, calleeCandidates (ICE)
// =====================================================================
class CallInfo {
  final String id;
  final String callerId;
  final String calleeId;
  final String callerName;
  final String calleeName;
  final String chatId;
  final String status;
  final bool video;
  final Map<String, dynamic>? offer;
  final DateTime? createdAt;
  final int duration;
  final List<String> hiddenFor;
  // group calls
  final bool isGroup;
  final String groupName;
  final List<String> members;
  final List<String> joined;
  final List<String> everJoined;
  final List<String> declined;
  final Map<String, String> memberNames;
  final Map<String, DateTime> invites; // people added mid-call: uid -> when
  final String? transferFrom; // 1-to-1 call this group call grew out of

  const CallInfo({
    required this.id,
    required this.callerId,
    required this.calleeId,
    required this.callerName,
    required this.calleeName,
    required this.chatId,
    required this.status,
    required this.video,
    required this.offer,
    required this.createdAt,
    required this.duration,
    this.hiddenFor = const [],
    this.isGroup = false,
    this.groupName = '',
    this.members = const [],
    this.joined = const [],
    this.everJoined = const [],
    this.declined = const [],
    this.memberNames = const {},
    this.invites = const {},
    this.transferFrom,
  });

  factory CallInfo.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return CallInfo(
      id: d.id,
      callerId: m['callerId'] as String? ?? '',
      calleeId: m['calleeId'] as String? ?? '',
      callerName: m['callerName'] as String? ?? 'Unknown',
      calleeName: m['calleeName'] as String? ?? 'Unknown',
      chatId: m['chatId'] as String? ?? '',
      status: m['status'] as String? ?? 'ended',
      video: m['video'] as bool? ?? false,
      offer: m['offer'] == null
          ? null
          : Map<String, dynamic>.from(m['offer'] as Map),
      createdAt: (m['createdAt'] as Timestamp?)?.toDate(),
      duration: (m['duration'] as num?)?.toInt() ?? 0,
      hiddenFor: List<String>.from(m['hiddenFor'] ?? const []),
      isGroup: m['isGroup'] as bool? ?? false,
      groupName: m['groupName'] as String? ?? '',
      members: List<String>.from(m['members'] ?? const []),
      joined: List<String>.from(m['joined'] ?? const []),
      everJoined: List<String>.from(m['everJoined'] ?? const []),
      declined: List<String>.from(m['declined'] ?? const []),
      memberNames: {
        for (final e in ((m['memberNames'] as Map?) ?? const {}).entries)
          e.key as String: e.value as String? ?? '',
      },
      invites: {
        for (final e in ((m['invites'] as Map?) ?? const {}).entries)
          if (e.value is Timestamp)
            e.key as String: (e.value as Timestamp).toDate(),
      },
      transferFrom: m['transferFrom'] as String?,
    );
  }

  bool isOutgoing(String me) => callerId == me;
  String otherName(String me) {
    if (isGroup) return groupName.isEmpty ? 'Group call' : groupName;
    return isOutgoing(me) ? calleeName : callerName;
  }

  String otherUid(String me) => isOutgoing(me) ? calleeId : callerId;
}

/// All calls the user took part in (history + incoming detection).
final callsProvider = StreamProvider<List<CallInfo>>((ref) {
  final uid = ref.watch(uidProvider);
  if (uid == null) return const Stream<List<CallInfo>>.empty();
  return ref
      .watch(firestoreProvider)
      .collection('calls')
      .where('members', arrayContains: uid)
      .snapshots()
      .map((q) {
        final list = q.docs.map(CallInfo.fromDoc).toList();
        final now = DateTime.now();
        list.sort((a, b) => (b.createdAt ?? now).compareTo(a.createdAt ?? now));
        return list;
      });
});

/// Call log as shown in the Calls tab: calls the user cleared are hidden.
final visibleCallsProvider = Provider<AsyncValue<List<CallInfo>>>((ref) {
  final uid = ref.watch(uidProvider);
  return ref
      .watch(callsProvider)
      .whenData((l) => l.where((c) => !c.hiddenFor.contains(uid)).toList());
});

/// Clears the call log for this user only (the other person keeps theirs).
Future<void> clearCallHistory(
  FirebaseFirestore db,
  String uid,
  List<CallInfo> calls,
) async {
  final batch = db.batch();
  var n = 0;
  for (final c in calls) {
    if (c.status == 'ringing') continue; // never hide a live call
    batch.update(db.collection('calls').doc(c.id), {
      'hiddenFor': FieldValue.arrayUnion([uid]),
    });
    if (++n >= 450) break; // batch limit is 500
  }
  if (n > 0) await batch.commit();
}

/// A fresh call that is ringing for me right now, or null.
final incomingCallProvider = Provider<CallInfo?>((ref) {
  final uid = ref.watch(uidProvider);
  final calls = ref.watch(callsProvider).asData?.value;
  if (uid == null || calls == null) return null;
  final now = DateTime.now();
  for (final c in calls) {
    if (c.status != 'ringing') continue;
    final DateTime? since;
    if (c.isGroup) {
      if (c.callerId == uid ||
          !c.members.contains(uid) ||
          c.declined.contains(uid) ||
          c.joined.contains(uid) ||
          c.everJoined.contains(uid)) {
        continue;
      }
      // People added in the middle of a call ring from the moment they were
      // added, not from when the call started.
      since = c.invites[uid] ?? c.createdAt;
    } else {
      if (c.calleeId != uid) continue;
      since = c.createdAt;
    }
    if (since == null || now.difference(since).inSeconds >= 45) continue;
    return c;
  }
  return null;
});

// =====================================================================
// Call state
// =====================================================================
enum CallPhase { idle, calling, ringing, connecting, connected, ended }

class CallState {
  final CallPhase phase;
  final int seconds;
  final bool muted;
  final bool speaker;
  final bool camOn;
  final bool frontCam;
  final bool video;
  final bool headset; // wired / bluetooth headset connected
  final String? error;

  const CallState({
    this.phase = CallPhase.idle,
    this.seconds = 0,
    this.muted = false,
    this.speaker = false,
    this.camOn = true,
    this.frontCam = true,
    this.video = false,
    this.headset = false,
    this.error,
  });

  CallState copyWith({
    CallPhase? phase,
    int? seconds,
    bool? muted,
    bool? speaker,
    bool? camOn,
    bool? frontCam,
    bool? video,
    bool? headset,
    String? error,
  }) {
    return CallState(
      phase: phase ?? this.phase,
      seconds: seconds ?? this.seconds,
      muted: muted ?? this.muted,
      speaker: speaker ?? this.speaker,
      camOn: camOn ?? this.camOn,
      frontCam: frontCam ?? this.frontCam,
      video: video ?? this.video,
      headset: headset ?? this.headset,
      error: error ?? this.error,
    );
  }

  String get timeText => formatDuration(seconds);

  String get statusText {
    switch (phase) {
      case CallPhase.idle:
      case CallPhase.calling:
        return 'Calling…';
      case CallPhase.ringing:
        return 'Ringing…';
      case CallPhase.connecting:
        return 'Connecting…';
      case CallPhase.connected:
        return timeText;
      case CallPhase.ended:
        return 'Call ended';
    }
  }
}

String formatDuration(int seconds) {
  final m = (seconds ~/ 60).toString().padLeft(2, '0');
  final s = (seconds % 60).toString().padLeft(2, '0');
  return '$m:$s';
}

// =====================================================================
// WebRTC + Firestore signalling
// =====================================================================
/// Live connection log shown on the voice call screen (for debugging).
final ValueNotifier<String> callDebug = ValueNotifier<String>('');

class CallNotifier extends Notifier<CallState> {
  /// Logs to the console and to the on-screen debug panel (last 12 lines).
  void ccLog(String msg) {
    debugPrint(msg);
    final t = DateTime.now();
    final stamp =
        '${t.minute.toString().padLeft(2, '0')}:${t.second.toString().padLeft(2, '0')}';
    final lines = callDebug.value.isEmpty
        ? <String>[]
        : callDebug.value.split('\n');
    lines.add('$stamp ${msg.replaceFirst('CC ', '')}');
    callDebug.value = lines
        .skip(lines.length > 12 ? lines.length - 12 : 0)
        .join('\n');
  }

  final localRenderer = RTCVideoRenderer();
  final remoteRenderer = RTCVideoRenderer();
  bool _renderersReady = false;
  bool _alive = true;

  RTCPeerConnection? _pc;
  MediaStream? _local;
  DocumentReference<Map<String, dynamic>>? _doc;
  StreamSubscription<dynamic>? _callSub;
  StreamSubscription<dynamic>? _candSub;
  Timer? _timer;
  Timer? _ringTimeout;

  bool _isCaller = false;
  bool _finished = true; // true while idle
  bool _answerApplied = false;
  bool _remoteSet = false;
  bool _wasConnected = false;
  bool _speakerForced = false; // user pressed Speaker while on a headset
  String? _headsetId;
  String? _chatId;
  String? _otherUid;
  String _otherName = '';
  String? _callId;
  final List<RTCIceCandidate> _pending = [];

  /// Id of the latest 1-to-1 call (kept after it ends until the next call).
  String? get lastCallId => _callId;
  String? get otherUid => _otherUid;
  String get otherName => _otherName;

  FirebaseFirestore get _db => ref.read(firestoreProvider);

  @override
  CallState build() {
    ref.onDispose(() {
      _alive = false;
      _teardown();
      localRenderer.dispose();
      remoteRenderer.dispose();
    });
    return const CallState();
  }

  void _emit(CallState s) {
    if (_alive) state = s;
  }

  // ------------------------------------------------------------ outgoing
  Future<void> startOutgoing({required Chat chat, required bool video}) async {
    if (state.phase != CallPhase.idle) return;
    final me = ref.read(uidProvider);
    if (me == null) return;

    callDebug.value = '';
    _isCaller = true;
    _finished = false;
    _wasConnected = false;
    _chatId = chat.id;
    _otherUid = chat.otherUid;
    _otherName = chat.name;
    _emit(
      CallState(
        phase: CallPhase.calling,
        video: video,
        camOn: video,
        speaker: video,
      ),
    );

    try {
      await _prepareMedia(video);
      _doc = _db.collection('calls').doc();
      _callId = _doc!.id;
      await _createPeerConnection(
        myCandidates: 'callerCandidates',
        theirCandidates: 'calleeCandidates',
      );

      final offer = await _pc!.createOffer();
      final myName = ref.read(currentUserProvider)?.name ?? 'Unknown';

      // Create the call doc BEFORE setLocalDescription so that ICE candidates
      // (generated right after) can be written under an existing parent.
      await _doc!.set({
        'callerId': me,
        'calleeId': chat.otherUid,
        'members': [me, chat.otherUid],
        'callerName': myName,
        'calleeName': chat.name,
        'chatId': chat.id,
        'video': video,
        'status': 'ringing',
        'offer': {'sdp': offer.sdp, 'type': offer.type},
        'createdAt': FieldValue.serverTimestamp(),
      });
      await _pc!.setLocalDescription(offer);

      // Ring the other phone even if their app is closed (free online sender).
      CallPushApi.notifyCall(_callId!);

      _listenCallDoc();
      _emit(state.copyWith(phase: CallPhase.ringing));

      _ringTimeout = Timer(const Duration(seconds: 45), () {
        if (!_wasConnected) _finish(reason: 'missed', setStatus: 'missed');
      });
    } catch (e, st) {
      ccLog('CC startOutgoing FAILED: $e');
      _emit(state.copyWith(error: _friendly(e)));
      await _finish(reason: 'error', setStatus: _doc != null ? 'ended' : null);
    }
  }

  // ------------------------------------------------------------ incoming
  Future<void> acceptIncoming(CallInfo call) async {
    if (state.phase != CallPhase.idle) return;
    final offer = call.offer;
    if (offer == null) return;

    callDebug.value = '';
    _isCaller = false;
    _finished = false;
    _wasConnected = false;
    _chatId = call.chatId;
    _otherUid = call.callerId;
    _otherName = call.callerName;
    _callId = call.id;
    _doc = _db.collection('calls').doc(call.id);
    _emit(
      CallState(
        phase: CallPhase.connecting,
        video: call.video,
        camOn: call.video,
        speaker: call.video,
      ),
    );

    try {
      await _prepareMedia(call.video);
      await _createPeerConnection(
        myCandidates: 'calleeCandidates',
        theirCandidates: 'callerCandidates',
      );
      await _pc!.setRemoteDescription(
        RTCSessionDescription(
          offer['sdp'] as String?,
          offer['type'] as String?,
        ),
      );
      _remoteSet = true;
      await _flushPending();

      final answer = await _pc!.createAnswer();
      await _pc!.setLocalDescription(answer);
      await _doc!.update({
        'answer': {'sdp': answer.sdp, 'type': answer.type},
        'status': 'accepted',
      });
      _listenCallDoc();
    } catch (e, st) {
      ccLog('CC acceptIncoming FAILED: $e');
      _emit(state.copyWith(error: _friendly(e)));
      await _finish(reason: 'error', setStatus: 'ended');
    }
  }

  Future<void> reject(String callId) async {
    try {
      await _db.collection('calls').doc(callId).update({'status': 'declined'});
    } catch (_) {}
  }

  // ------------------------------------------------------------ shared
  Future<void> _prepareMedia(bool video) async {
    if (!_renderersReady) {
      await localRenderer.initialize();
      await remoteRenderer.initialize();
      _renderersReady = true;
    }
    _local = await navigator.mediaDevices.getUserMedia({
      'audio': true,
      'video': video ? {'facingMode': 'user'} : false,
    });
    localRenderer.srcObject = _local;
    _speakerForced = false;
    try {
      await Helper.setSpeakerphoneOn(video);
    } catch (_) {}
    // Follow headphones / bluetooth being plugged in or removed mid-call.
    navigator.mediaDevices.ondevicechange = (_) => _routeAudio(beep: true);
    await _routeAudio();
  }

  static bool _isHeadset(MediaDeviceInfo d) {
    final k = '${d.deviceId} ${d.label}'.toLowerCase();
    return k.contains('bluetooth') ||
        k.contains('headset') ||
        k.contains('headphone') ||
        k.contains('wired');
  }

  /// Sends call audio to a connected headset (wired or bluetooth) and back to
  /// earpiece / speaker when it is removed.
  Future<void> _routeAudio({bool beep = false}) async {
    if (!_alive || _finished) return;
    try {
      final devices = await navigator.mediaDevices.enumerateDevices();
      MediaDeviceInfo? headset;
      for (final d in devices) {
        if (d.kind == 'audiooutput' && _isHeadset(d)) {
          headset = d;
          break;
        }
      }
      final has = headset != null;
      final changed = has != state.headset;
      _headsetId = headset?.deviceId;
      if (has && !_speakerForced) {
        await Helper.selectAudioOutput(headset.deviceId);
        _emit(state.copyWith(headset: true, speaker: false));
      } else if (!has) {
        _speakerForced = false;
        await Helper.setSpeakerphoneOn(state.video);
        _emit(state.copyWith(headset: false, speaker: state.video));
      } else {
        _emit(state.copyWith(headset: true));
      }
      if (beep && changed) SystemSound.play(SystemSoundType.click);
    } catch (_) {}
  }

  Future<void> _createPeerConnection({
    required String myCandidates,
    required String theirCandidates,
  }) async {
    final cfg = await IceServers.config();
    ccLog('CC iceServers: ${(cfg['iceServers'] as List).length}');
    final pc = await createPeerConnection(cfg);
    // final pc = await createPeerConnection(await IceServers.config());
    _pc = pc;

    for (final track in _local!.getTracks()) {
      await pc.addTrack(track, _local!);
    }

    pc.onIceConnectionState = (s) => ccLog('CC ICE state: $s');
    // pc.onIceCandidate = (c) {
    //   debugPrint('CC local candidate: ${c.candidate}');
    //   ccLog(
    //     'CC local cand: ${RegExp(r'typ (\w+)').firstMatch(c.candidate ?? '')?.group(1)}',
    //   );
    //   if (c.candidate == null || _doc == null) return;
    //   _doc!.collection(myCandidates).add({
    //     'candidate': c.candidate,
    //     'sdpMid': c.sdpMid,
    //     'sdpMLineIndex': c.sdpMLineIndex,
    //   });
    // };
    pc.onIceCandidate = (c) async {
      if (c.candidate == null || _doc == null) return;

      try {
        await _doc!.collection(myCandidates).add({
          'candidate': c.candidate,
          'sdpMid': c.sdpMid,
          'sdpMLineIndex': c.sdpMLineIndex,
        });

        ccLog('CC Candidate uploaded');
      } catch (e) {
        ccLog('CC Candidate upload ERROR: $e');
      }
    };
    pc.onTrack = (event) {
      if (event.streams.isNotEmpty) {
        remoteRenderer.srcObject = event.streams.first;
      }
    };

    pc.onConnectionState = (s) {
      ccLog('CC connection state: $s');
      if (s == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
        _onConnected();
      } else if (s == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
        _finish(reason: 'ended', setStatus: 'ended');
      }
    };

    _candSub = _doc!.collection(theirCandidates).snapshots().listen((snap) {
      for (final change in snap.docChanges) {
        if (change.type != DocumentChangeType.added) continue;
        final d = change.doc.data();
        if (d == null) continue;
        ccLog(
          'CC remote cand: ${RegExp(r'typ (\w+)').firstMatch((d['candidate'] as String?) ?? '')?.group(1)}',
        );
        _addRemoteCandidate(
          RTCIceCandidate(
            d['candidate'] as String?,
            d['sdpMid'] as String?,
            d['sdpMLineIndex'] as int?,
          ),
        );
      }
    });
  }

  // Future<void> _addRemoteCandidate(RTCIceCandidate c) async {
  //   if (_remoteSet && _pc != null) {
  //     try {
  //       await _pc!.addCandidate(c);
  //     } catch (_) {}
  //   } else {
  //     _pending.add(c); // remote description not applied yet
  //   }
  // }
  Future<void> _addRemoteCandidate(RTCIceCandidate c) async {
    if (_remoteSet && _pc != null) {
      try {
        await _pc!.addCandidate(c);
        ccLog('CC Remote candidate added');
      } catch (e) {
        ccLog('CC Remote candidate ERROR: $e');
      }
    } else {
      _pending.add(c);
      ccLog('CC Candidate queued');
    }
  }

  Future<void> _flushPending() async {
    final items = List<RTCIceCandidate>.from(_pending);
    _pending.clear();
    for (final c in items) {
      // try {
      //   await _pc?.addCandidate(c);
      // } catch (_) {}
      try {
        await _pc!.addCandidate(c);
        ccLog('CC222 Remote candidate added');
      } catch (e) {
        ccLog('CC 22Remote candidate ERROR: $e');
      }
    }
  }

  void _listenCallDoc() {
    _callSub = _doc!.snapshots().listen((snap) async {
      final d = snap.data();
      if (d == null || _finished) return;

      // Caller: apply the callee's answer once.
      if (_isCaller && !_answerApplied && d['answer'] != null) {
        _answerApplied = true;
        ccLog('CC answer received');
        final a = Map<String, dynamic>.from(d['answer'] as Map);
        try {
          await _pc?.setRemoteDescription(
            RTCSessionDescription(a['sdp'] as String?, a['type'] as String?),
          );
          _remoteSet = true;
          await _flushPending();
          _emit(state.copyWith(phase: CallPhase.connecting));
        } catch (e) {
          _emit(state.copyWith(error: _friendly(e)));
          _finish(reason: 'error', setStatus: 'ended');
        }
      }

      final status = d['status'] as String?;
      if (status == 'declined' || status == 'ended' || status == 'missed') {
        _finish(reason: status!);
      }
    });
  }

  void _onConnected() {
    if (_wasConnected || _finished) return;
    _wasConnected = true;
    _ringTimeout?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      _emit(state.copyWith(seconds: state.seconds + 1));
    });
    _emit(state.copyWith(phase: CallPhase.connected));
  }

  // ------------------------------------------------------------ ending
  Future<void> hangUp() async {
    if (_finished) return;
    if (_wasConnected || _isCaller) {
      await _finish(
        reason: _wasConnected ? 'ended' : 'cancelled',
        setStatus: 'ended',
      );
    } else {
      await _finish(reason: 'declined', setStatus: 'declined');
    }
  }

  /// Closes this 1-to-1 call without telling the other person it ended, because
  /// the call is being moved into a group call. The screen is replaced by the
  /// group call screen, so no "ended" state is shown.
  Future<void> endForTransfer() async {
    if (_finished) return;
    await _finish(reason: 'ended', silent: true);
  }

  Future<void> _finish({
    required String reason,
    String? setStatus,
    bool silent = false,
  }) async {
    if (_finished) return;
    _finished = true;

    final secs = state.seconds;
    final video = state.video;
    final wasConnected = _wasConnected;
    final doc = _doc;
    final chatId = _chatId;
    final other = _otherUid;
    final caller = _isCaller;

    if (setStatus != null && doc != null) {
      try {
        await doc.update({
          'status': setStatus,
          'endedAt': FieldValue.serverTimestamp(),
          'duration': secs,
        });
      } catch (_) {}
    }

    // Caller gave up before it was answered: stop the ringing on their phone.
    if (caller && !wasConnected && doc != null && reason != 'error') {
      CallPushApi.notifyCancel(doc.id);
    }

    // Only the caller writes the chat log, so it is not duplicated.
    if (caller && reason != 'error' && chatId != null && other != null) {
      final me = ref.read(uidProvider);
      if (me != null) {
        try {
          await ref
              .read(chatRepositoryProvider)
              .addCallLog(
                chatId,
                me,
                other,
                _logText(reason, wasConnected, secs, video),
                video,
              );
        } catch (_) {}
      }
    }

    await _teardown();
    _emit(silent ? const CallState() : state.copyWith(phase: CallPhase.ended));
  }

  String _logText(String reason, bool wasConnected, int secs, bool video) {
    final kind = video ? 'Video call' : 'Voice call';
    if (wasConnected) return '$kind, ${formatDuration(secs)}';
    switch (reason) {
      case 'declined':
        return '$kind declined';
      case 'cancelled':
        return 'Cancelled $kind';
      default:
        return 'Missed ${kind.toLowerCase()}';
    }
  }

  Future<void> _teardown() async {
    try {
      navigator.mediaDevices.ondevicechange = null;
    } catch (_) {}
    _timer?.cancel();
    _ringTimeout?.cancel();
    await _callSub?.cancel();
    await _candSub?.cancel();
    _callSub = null;
    _candSub = null;
    try {
      for (final t in _local?.getTracks() ?? <MediaStreamTrack>[]) {
        await t.stop();
      }
      await _local?.dispose();
    } catch (_) {}
    _local = null;
    try {
      await _pc?.close();
    } catch (_) {}
    _pc = null;
    if (_renderersReady && _alive) {
      localRenderer.srcObject = null;
      remoteRenderer.srcObject = null;
    }
    _pending.clear();
    _answerApplied = false;
    _remoteSet = false;
  }

  /// Called by the call screen after it has closed itself.
  void reset() {
    if (state.phase == CallPhase.ended) _emit(const CallState());
  }

  // ------------------------------------------------------------ controls
  void toggleMute() {
    final muted = !state.muted;
    for (final t in _local?.getAudioTracks() ?? <MediaStreamTrack>[]) {
      t.enabled = !muted;
    }
    _emit(state.copyWith(muted: muted));
  }

  Future<void> toggleSpeaker() async {
    final on = !state.speaker;
    _speakerForced = on;
    try {
      if (on) {
        await Helper.setSpeakerphoneOn(true);
      } else if (state.headset && _headsetId != null) {
        await Helper.selectAudioOutput(_headsetId!); // back to the headset
      } else {
        await Helper.setSpeakerphoneOn(false);
      }
    } catch (_) {}
    _emit(state.copyWith(speaker: on));
  }

  void toggleCam() {
    final on = !state.camOn;
    for (final t in _local?.getVideoTracks() ?? <MediaStreamTrack>[]) {
      t.enabled = on;
    }
    _emit(state.copyWith(camOn: on));
  }

  Future<void> flipCam() async {
    final tracks = _local?.getVideoTracks() ?? <MediaStreamTrack>[];
    if (tracks.isEmpty) return;
    await Helper.switchCamera(tracks.first);
    _emit(state.copyWith(frontCam: !state.frontCam));
  }

  String _friendly(Object e) {
    final msg = e.toString().toLowerCase();
    if (msg.contains('permission') || msg.contains('notallowed')) {
      return 'Microphone/camera permission denied.';
    }
    return 'Call failed. Check your connection and try again.';
  }
}

final callProvider = NotifierProvider<CallNotifier, CallState>(
  CallNotifier.new,
);
