import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectingapp/core/ice_servers.dart';
import 'package:connectingapp/core/providers.dart';
import 'package:connectingapp/core/user_repository.dart';
import 'package:connectingapp/features/chat/call_provider.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../core/callpush_api.dart';

// =====================================================================
// Group calls: a WebRTC "mesh" (every person connects to every other
// person). Works well for up to 8 people on a good connection.
//
// Firestore: calls/{callId}
//   isGroup: true, callerId, members[], memberNames{uid: name}, groupName,
//   video, status: ringing | ended | missed,
//   joined[]   people who are in the call right now
//   everJoined[] people who joined at any time (for the call log)
//   declined[] people who pressed Decline
//   invites{uid: time} people added in the middle of the call
//   transferFrom: id of the 1-to-1 call this call grew out of
//   subcollection signals/{id}: {from, to, type: offer|answer|candidate, ...}
//
// Who sends the offer? For every pair, the person whose uid sorts first.
// This avoids both sides offering at once and also works when two people
// join at the same moment.
// =====================================================================

const int kMaxGroupMembers = 8; // people in the call at once, including me

class GroupCallState {
  final CallPhase phase;
  final String title;
  final bool video;
  final bool muted;
  final bool speaker;
  final bool camOn;
  final bool frontCam;
  final bool headset;
  final int seconds;
  final Map<String, String> names; // other members: uid -> name
  final Set<String> connected; // peers with a live connection
  final Set<String> joined; // everybody currently in the call
  final Set<String> declined;
  final Set<String> left; // joined earlier, then hung up
  final Set<String> streams; // peers whose remote stream is attached
  final String? error;

  const GroupCallState({
    this.phase = CallPhase.idle,
    this.title = '',
    this.video = false,
    this.muted = false,
    this.speaker = false,
    this.camOn = true,
    this.frontCam = true,
    this.headset = false,
    this.seconds = 0,
    this.names = const {},
    this.connected = const {},
    this.joined = const {},
    this.declined = const {},
    this.left = const {},
    this.streams = const {},
    this.error,
  });

  GroupCallState copyWith({
    CallPhase? phase,
    String? title,
    bool? video,
    bool? muted,
    bool? speaker,
    bool? camOn,
    bool? frontCam,
    bool? headset,
    int? seconds,
    Map<String, String>? names,
    Set<String>? connected,
    Set<String>? joined,
    Set<String>? declined,
    Set<String>? left,
    Set<String>? streams,
    String? error,
  }) {
    return GroupCallState(
      phase: phase ?? this.phase,
      title: title ?? this.title,
      video: video ?? this.video,
      muted: muted ?? this.muted,
      speaker: speaker ?? this.speaker,
      camOn: camOn ?? this.camOn,
      frontCam: frontCam ?? this.frontCam,
      headset: headset ?? this.headset,
      seconds: seconds ?? this.seconds,
      names: names ?? this.names,
      connected: connected ?? this.connected,
      joined: joined ?? this.joined,
      declined: declined ?? this.declined,
      left: left ?? this.left,
      streams: streams ?? this.streams,
      error: error ?? this.error,
    );
  }

  String get statusText {
    switch (phase) {
      case CallPhase.idle:
      case CallPhase.calling:
        return 'Calling…';
      case CallPhase.ringing:
      case CallPhase.connecting:
        return 'Connecting…';
      case CallPhase.connected:
        return formatDuration(seconds);
      case CallPhase.ended:
        return 'Call ended';
    }
  }

  /// Status line under a participant's name.
  String peerStatus(String uid) {
    if (left.contains(uid)) return 'Left the call';
    if (declined.contains(uid)) return 'Declined';
    if (connected.contains(uid)) return 'Connected';
    if (joined.contains(uid)) return 'Connecting…';
    return 'Calling…';
  }
}

class _Peer {
  _Peer(this.uid, this.pc, this.renderer);
  final String uid;
  final RTCPeerConnection pc;
  final RTCVideoRenderer renderer;
}

class GroupCallNotifier extends Notifier<GroupCallState> {
  final localRenderer = RTCVideoRenderer();

  /// Remote video renderers by uid (read by the call screen).
  final Map<String, RTCVideoRenderer> renderers = {};

  bool _localReady = false;
  bool _alive = true;
  bool _finished = true; // true while idle
  bool _wasConnected = false;
  bool _speakerForced = false;
  String? _headsetId;
  String? _me;

  MediaStream? _local;
  DocumentReference<Map<String, dynamic>>? _doc;
  StreamSubscription<dynamic>? _docSub;
  StreamSubscription<dynamic>? _sigSub;
  Timer? _timer;
  Timer? _ringTimeout;

  final Map<String, _Peer> _peers = {};
  final Map<String, List<RTCIceCandidate>> _queued = {};
  final Set<String> _remoteSet = {};
  final Set<String> _seenJoined = {};
  final Set<String> _offered = {};
  Future<void> _chain = Future<void>.value();

  FirebaseFirestore get _db => ref.read(firestoreProvider);

  @override
  GroupCallState build() {
    ref.onDispose(() {
      _alive = false;
      _teardown();
      localRenderer.dispose();
    });
    return const GroupCallState();
  }

  void _emit(GroupCallState s) {
    if (_alive) state = s;
  }

  static String titleFor(Iterable<String> names) {
    final list = names.toList();
    if (list.isEmpty) return 'Group call';
    final first = list.take(2).join(', ');
    return list.length > 2 ? '$first +${list.length - 2}' : first;
  }

  // ------------------------------------------------------------ start
  /// [invitees] is uid -> display name (everyone except me).
  ///
  /// [transferFrom] is set when a 1-to-1 call is being turned into a group
  /// call: the old call is marked ended once this one exists.
  Future<void> startOutgoing({
    required Map<String, String> invitees,
    required bool video,
    String? transferFrom,
    int transferSeconds = 0,
  }) async {
    if (state.phase != CallPhase.idle) return;
    final me = ref.read(uidProvider);
    if (me == null || invitees.isEmpty) return;
    if (invitees.length + 1 > kMaxGroupMembers) return;

    final myName = ref.read(currentUserProvider)?.name ?? 'Unknown';
    final title = titleFor(invitees.values);
    _finished = false;
    _wasConnected = false;
    _doc = _db.collection('calls').doc();
    _emit(
      GroupCallState(
        phase: CallPhase.calling,
        title: title,
        video: video,
        camOn: video,
        speaker: video,
        names: invitees,
      ),
    );

    try {
      await _prepareMedia(video);
      await _doc!.set({
        'isGroup': true,
        'callerId': me,
        'calleeId': '',
        'callerName': myName,
        'calleeName': title,
        'groupName': title,
        'chatId': '',
        'members': [me, ...invitees.keys],
        'memberNames': {me: myName, ...invitees},
        'video': video,
        'status': 'ringing',
        'joined': <String>[],
        'everJoined': <String>[],
        'declined': <String>[],
        if (transferFrom != null) 'transferFrom': transferFrom,
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (transferFrom != null) {
        try {
          await _db.collection('calls').doc(transferFrom).update({
            'status': 'ended',
            'endedAt': FieldValue.serverTimestamp(),
            'duration': transferSeconds,
            'transferred': true,
          });
        } catch (_) {}
      }
      CallPushApi.notifyCall(_doc!.id); // ring closed apps too
      await _join(me);
      // Nobody picked up: mark as missed after 45 s.
      _ringTimeout = Timer(const Duration(seconds: 45), () {
        if (!_wasConnected && _peers.isEmpty) _finish(setStatus: 'missed');
      });
    } catch (e) {
      _emit(state.copyWith(error: _friendly(e)));
      await _finish(setStatus: 'ended');
    }
  }

  Future<void> acceptIncoming(CallInfo call) async {
    if (state.phase != CallPhase.idle) return;
    final me = ref.read(uidProvider);
    if (me == null) return;

    _finished = false;
    _wasConnected = false;
    _doc = _db.collection('calls').doc(call.id);
    _emit(
      GroupCallState(
        phase: CallPhase.connecting,
        title: call.groupName.isEmpty ? 'Group call' : call.groupName,
        video: call.video,
        camOn: call.video,
        speaker: call.video,
        names: {
          for (final e in call.memberNames.entries)
            if (e.key != me) e.key: e.value,
        },
      ),
    );

    try {
      await _prepareMedia(call.video);
      await _join(me);
    } catch (e) {
      _emit(state.copyWith(error: _friendly(e)));
      await _finish();
    }
  }

  Future<void> decline(String callId) async {
    final me = ref.read(uidProvider);
    if (me == null) return;
    try {
      await _db.collection('calls').doc(callId).update({
        'declined': FieldValue.arrayUnion([me]),
      });
    } catch (_) {}
  }

  // ------------------------------------------------------------ joining
  Future<void> _join(String me) async {
    _me = me;
    // Listen for signals BEFORE announcing that I joined, so nothing is lost.
    _sigSub = _doc!
        .collection('signals')
        .where('to', isEqualTo: me)
        .snapshots()
        .listen((snap) {
          for (final ch in snap.docChanges) {
            if (ch.type != DocumentChangeType.added) continue;
            final d = ch.doc.data();
            if (d == null) continue;
            _chain = _chain
                .then<void>((_) => _onSignal(d))
                .catchError((Object _) {});
          }
        });
    await _doc!.update({
      'joined': FieldValue.arrayUnion([me]),
      'everJoined': FieldValue.arrayUnion([me]),
    });
    _docSub = _doc!.snapshots().listen(_onCallDoc);
  }

  void _onCallDoc(DocumentSnapshot<Map<String, dynamic>> snap) {
    final d = snap.data();
    final me = _me;
    if (d == null || _finished || me == null) return;

    final status = d['status'] as String?;
    if (status == 'ended' || status == 'missed') {
      _finish();
      return;
    }

    final joined = Set<String>.from(d['joined'] ?? const <String>[]);
    final declined = Set<String>.from(d['declined'] ?? const <String>[]);
    final everJoined = Set<String>.from(d['everJoined'] ?? const <String>[]);
    final members = List<String>.from(d['members'] ?? const <String>[]);
    final nameMap = <String, String>{
      for (final e in ((d['memberNames'] as Map?) ?? const {}).entries)
        e.key as String: e.value as String? ?? '',
    };
    // Everybody except me, including people added after the call started.
    final names = <String, String>{
      for (final u in members)
        if (u != me)
          u: (nameMap[u] ?? '').isNotEmpty
              ? nameMap[u]!
              : (state.names[u] ?? 'User'),
    };
    // Joined at some point but not in the call any more = hung up.
    final left = everJoined.difference(joined)..remove(me);
    _emit(
      state.copyWith(
        joined: joined,
        declined: declined,
        names: names,
        left: left,
        title: titleFor(names.values),
      ),
    );

    for (final uid in joined) {
      if (uid == me) continue;
      _seenJoined.add(uid);
      // The person whose uid sorts first sends the offer.
      if (me.compareTo(uid) < 0 &&
          !_peers.containsKey(uid) &&
          !_offered.contains(uid)) {
        _offerTo(uid);
      }
    }

    // Someone left.
    for (final uid in _peers.keys.toList()) {
      if (_seenJoined.contains(uid) && !joined.contains(uid)) _closePeer(uid);
    }

    // Everybody else has left -> end my side too.
    if (_wasConnected && joined.where((u) => u != me).isEmpty) {
      _finish();
    }
  }

  // ------------------------------------------------------------ add people
  /// Rings more friends and brings them into the ongoing call. Returns false
  /// when nothing could be added.
  Future<bool> addPeople(Map<String, String> people) async {
    final doc = _doc;
    if (doc == null || _finished || people.isEmpty) return false;
    final active =
        1 +
        state.names.keys
            .where(
              (u) => !state.left.contains(u) && !state.declined.contains(u),
            )
            .length;
    final room = kMaxGroupMembers - active;
    if (room <= 0) return false;

    var added = 0;
    final addedUids = <String>[];
    for (final e in people.entries.take(room)) {
      try {
        // One person per update (the security rules check each addition).
        await doc.update({
          'members': FieldValue.arrayUnion([e.key]),
          'memberNames.${e.key}': e.value,
          'invites.${e.key}': FieldValue.serverTimestamp(),
          'declined': FieldValue.arrayRemove([e.key]),
          'everJoined': FieldValue.arrayRemove([e.key]),
        });
        added++;
        addedUids.add(e.key);
      } catch (_) {}
    }
    if (addedUids.isNotEmpty) CallPushApi.notifyCall(doc.id, only: addedUids);
    return added > 0;
  }

  // ------------------------------------------------------------ signalling
  Future<void> _signal(String to, Map<String, dynamic> data) async {
    final doc = _doc;
    if (doc == null || _me == null) return;
    await doc.collection('signals').add({
      'from': _me,
      'to': to,
      ...data,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> _offerTo(String uid) async {
    _offered.add(uid);
    try {
      final peer = await _createPeer(uid);
      final offer = await peer.pc.createOffer();
      await peer.pc.setLocalDescription(offer);
      await _signal(uid, {
        'type': 'offer',
        'sdp': offer.sdp,
        'sdpType': offer.type,
      });
    } catch (_) {
      _offered.remove(uid);
      await _closePeer(uid);
    }
  }

  Future<void> _onSignal(Map<String, dynamic> d) async {
    final from = d['from'] as String?;
    if (from == null || _finished) return;

    switch (d['type']) {
      case 'offer':
        {
          if (_peers.containsKey(from)) return; // duplicate
          final peer = await _createPeer(from);
          await peer.pc.setRemoteDescription(
            RTCSessionDescription(d['sdp'] as String?, d['sdpType'] as String?),
          );
          _remoteSet.add(from);
          await _flush(from);
          final answer = await peer.pc.createAnswer();
          await peer.pc.setLocalDescription(answer);
          await _signal(from, {
            'type': 'answer',
            'sdp': answer.sdp,
            'sdpType': answer.type,
          });
        }
      case 'answer':
        {
          final peer = _peers[from];
          if (peer == null || _remoteSet.contains(from)) return;
          await peer.pc.setRemoteDescription(
            RTCSessionDescription(d['sdp'] as String?, d['sdpType'] as String?),
          );
          _remoteSet.add(from);
          await _flush(from);
        }
      case 'candidate':
        {
          final c = RTCIceCandidate(
            d['candidate'] as String?,
            d['sdpMid'] as String?,
            (d['sdpMLineIndex'] as num?)?.toInt(),
          );
          final peer = _peers[from];
          if (peer != null && _remoteSet.contains(from)) {
            try {
              await peer.pc.addCandidate(c);
            } catch (_) {}
          } else {
            _queued.putIfAbsent(from, () => []).add(c);
          }
        }
    }
  }

  Future<void> _flush(String uid) async {
    final items = _queued.remove(uid) ?? <RTCIceCandidate>[];
    final pc = _peers[uid]?.pc;
    for (final c in items) {
      try {
        await pc?.addCandidate(c);
      } catch (_) {}
    }
  }

  // ------------------------------------------------------------ peers
  Future<_Peer> _createPeer(String uid) async {
    final pc = await createPeerConnection(await IceServers.config());
    final renderer = RTCVideoRenderer();
    await renderer.initialize();
    final peer = _Peer(uid, pc, renderer);
    _peers[uid] = peer;
    renderers[uid] = renderer;

    for (final track in _local!.getTracks()) {
      await pc.addTrack(track, _local!);
    }

    pc.onIceCandidate = (c) {
      if (c.candidate == null) return;
      _signal(uid, {
        'type': 'candidate',
        'candidate': c.candidate,
        'sdpMid': c.sdpMid,
        'sdpMLineIndex': c.sdpMLineIndex,
      });
    };

    pc.onTrack = (event) {
      if (event.streams.isEmpty) return;
      renderer.srcObject = event.streams.first;
      _emit(state.copyWith(streams: {...state.streams, uid}));
    };

    pc.onConnectionState = (s) {
      if (s == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
        _peerConnected(uid);
      } else if (s == RTCPeerConnectionState.RTCPeerConnectionStateFailed ||
          s == RTCPeerConnectionState.RTCPeerConnectionStateClosed) {
        _closePeer(uid);
      }
    };
    return peer;
  }

  void _peerConnected(String uid) {
    if (_finished) return;
    _emit(state.copyWith(connected: {...state.connected, uid}));
    if (_wasConnected) return;
    _wasConnected = true;
    _ringTimeout?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      _emit(state.copyWith(seconds: state.seconds + 1));
    });
    _emit(state.copyWith(phase: CallPhase.connected));
  }

  Future<void> _closePeer(String uid) async {
    final peer = _peers.remove(uid);
    if (peer == null) return;
    renderers.remove(uid);
    _remoteSet.remove(uid);
    _queued.remove(uid);
    _offered.remove(uid);
    _emit(
      state.copyWith(
        connected: {...state.connected}..remove(uid),
        streams: {...state.streams}..remove(uid),
      ),
    );
    try {
      await peer.pc.close();
    } catch (_) {}
    // Give the UI a moment to stop drawing this renderer before disposing it.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    try {
      peer.renderer.srcObject = null;
      await peer.renderer.dispose();
    } catch (_) {}
  }

  // ------------------------------------------------------------ media
  Future<void> _prepareMedia(bool video) async {
    if (!_localReady) {
      await localRenderer.initialize();
      _localReady = true;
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

  // ------------------------------------------------------------ ending
  Future<void> hangUp() => _finish();

  /// [setStatus] is only used by the caller when nobody answered.
  Future<void> _finish({String? setStatus}) async {
    if (_finished) return;
    _finished = true;
    _ringTimeout?.cancel();
    _timer?.cancel();

    final doc = _doc;
    final me = _me;
    final secs = state.seconds;
    if (doc != null) {
      try {
        if (setStatus != null) {
          CallPushApi.notifyCancel(doc.id);
          await doc.update({
            'status': setStatus,
            'endedAt': FieldValue.serverTimestamp(),
            'duration': secs,
            if (me != null) 'joined': FieldValue.arrayRemove([me]),
          });
        } else if (me != null) {
          await doc.update({
            'joined': FieldValue.arrayRemove([me]),
          });
          // The last person to leave closes the call for everyone.
          final snap = await doc.get();
          final left = List<dynamic>.from(snap.data()?['joined'] ?? const []);
          if (left.isEmpty && snap.data()?['status'] == 'ringing') {
            await doc.update({
              'status': 'ended',
              'endedAt': FieldValue.serverTimestamp(),
              'duration': secs,
            });
          }
        }
      } catch (_) {}
    }

    await _teardown();
    _emit(state.copyWith(phase: CallPhase.ended));
  }

  Future<void> _teardown() async {
    try {
      navigator.mediaDevices.ondevicechange = null;
    } catch (_) {}
    _timer?.cancel();
    _ringTimeout?.cancel();
    await _docSub?.cancel();
    await _sigSub?.cancel();
    _docSub = null;
    _sigSub = null;

    for (final p in _peers.values.toList()) {
      try {
        await p.pc.close();
      } catch (_) {}
      try {
        p.renderer.srcObject = null;
        await p.renderer.dispose();
      } catch (_) {}
    }
    _peers.clear();
    renderers.clear();
    _queued.clear();
    _remoteSet.clear();
    _seenJoined.clear();
    _offered.clear();

    try {
      for (final t in _local?.getTracks() ?? <MediaStreamTrack>[]) {
        await t.stop();
      }
      await _local?.dispose();
    } catch (_) {}
    _local = null;
    if (_localReady && _alive) localRenderer.srcObject = null;
  }

  /// Called by the call screen after it has closed itself.
  void reset() {
    if (state.phase == CallPhase.ended) _emit(const GroupCallState());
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
        await Helper.selectAudioOutput(_headsetId!);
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

final groupCallProvider = NotifierProvider<GroupCallNotifier, GroupCallState>(
  GroupCallNotifier.new,
);
