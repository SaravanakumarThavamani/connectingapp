import 'package:connectingapp/const/color_constant.dart';
import 'dart:async';
import 'package:connectingapp/core/call_push.dart';
import 'package:connectingapp/core/friend_repository.dart';
import 'package:connectingapp/core/ice_servers.dart';
import 'package:connectingapp/core/providers.dart';
import 'package:connectingapp/core/push_service.dart';
import 'package:connectingapp/core/user_repository.dart';
import 'package:connectingapp/features/calls/calls_screen.dart';
import 'package:connectingapp/features/chat/group_call_picker.dart';
import 'package:connectingapp/features/chat/group_call_provider.dart';
import 'package:connectingapp/features/chat/call_launcher.dart';
import 'package:connectingapp/features/chat/call_provider.dart';
import 'package:connectingapp/features/chat/chat_list.dart';
import 'package:connectingapp/features/chat/chat_provider.dart';
import 'package:connectingapp/features/chat/incoming_call_screen.dart';
import 'package:connectingapp/features/contacts/contacts_screen.dart';
import 'package:connectingapp/features/profile/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_callkit_incoming/entities/entities.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class MainScreen extends ConsumerStatefulWidget {
  const MainScreen({super.key});

  @override
  ConsumerState<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends ConsumerState<MainScreen>
    with WidgetsBindingObserver {
  String? _shownCallId; // avoid showing the same incoming call twice
  final Set<String> _kitHandled = {}; // call ids already answered via CallKit
  StreamSubscription<dynamic>? _kitSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final user = ref.read(firebaseAuthProvider).currentUser;
      if (user == null) return;
      final repo = ref.read(userRepositoryProvider);
      try {
        await repo.ensureProfile(user); // safety net
        await repo.setOnline(user.uid, true);
      } catch (_) {}
      // Free push notifications (token saved to users/{uid}.fcmTokens).
      ref.read(pushServiceProvider).start(user.uid, onOpen: _onPushOpen);
      IceServers.warmUp(); // have TURN ready before the first call
      _startCallKit();
    });
  }

  // ------------------------------------------------ native incoming call UI
  Future<void> _startCallKit() async {
    try {
      // Android 13+ notifications and Android 14+ full-screen call alerts.
      await FlutterCallkitIncoming.requestNotificationPermission({
        'title': 'Notification permission',
        'rationaleMessagePermission':
            'Notification permission is required to show incoming calls.',
        'postNotificationMessageRequired':
            'Please allow notifications in Settings to receive calls.',
      });
      await FlutterCallkitIncoming.requestFullIntentPermission();
    } catch (_) {}

    _kitSub?.cancel();
    _kitSub = FlutterCallkitIncoming.onEvent.listen((event) {
      if (event == null) return;
      final body = Map<String, dynamic>.from(event.body as Map? ?? const {});
      final id = body['id']?.toString();
      if (id == null) return;
      switch (event.event) {
        case Event.actionCallAccept:
          _answerFromKit(id);
        case Event.actionCallDecline:
          if (_kitHandled.add('d$id')) {
            CallPush.declineCall(id, uid: ref.read(uidProvider));
          }
        default:
          break;
      }
    });

    // App was launched by tapping Accept while it was closed.
    try {
      final active = await FlutterCallkitIncoming.activeCalls();
      if (active is List) {
        for (final c in active) {
          final m = Map<String, dynamic>.from(c as Map);
          if (m['isAccepted'] == true && m['id'] != null) {
            _answerFromKit(m['id'].toString());
          }
        }
      }
    } catch (_) {}
  }

  Future<void> _answerFromKit(String callId) async {
    if (!_kitHandled.add(callId)) return;
    try {
      final snap = await ref
          .read(firestoreProvider)
          .collection('calls')
          .doc(callId)
          .get();
      if (!snap.exists || !mounted) {
        debugPrint('CC accept: call doc missing or screen unmounted ($callId)');
        return;
      }
      final call = CallInfo.fromDoc(snap);
      if (call.status != 'ringing' && call.status != 'accepted') {
        debugPrint('CC accept: call already ${call.status}, ignoring');
        return;
      }
      if (ref.read(callProvider).phase != CallPhase.idle ||
          ref.read(groupCallProvider).phase != CallPhase.idle) {
        debugPrint('CC accept: busy in another call');
        return;
      }
      debugPrint(
        'CC accept: answering $callId (offer present: ${call.offer != null})',
      );
      _shownCallId = call.id; // do not also show the in-app ring screen
      if (call.isGroup) {
        ref.read(groupCallProvider.notifier).acceptIncoming(call);
        openGroupCallScreen(context);
      } else {
        ref.read(callProvider.notifier).acceptIncoming(call);
        final photo = ref.read(userProvider(call.callerId)).asData?.value;
        openCallScreen(
          context,
          video: call.video,
          name: call.callerName,
          photoUrl: photo?.photoUrl,
        );
      }
    } catch (e, st) {
      debugPrint('CC accept FAILED: $e\n$st');
    }
  }

  /// A notification was tapped: jump to the matching tab.
  void _onPushOpen(Map<String, dynamic> data) {
    final nav = ref.read(navIndexProvider.notifier);
    switch (data['type']) {
      case 'message':
        nav.set(0);
      case 'call':
        nav.set(1);
      case 'friend_request':
      case 'friend_accept':
        nav.set(2);
    }
  }

  Future<void> _joinTransferred(CallInfo call) async {
    final nav = Navigator.of(context);
    final phase = ref.read(callProvider).phase;
    final inCall = phase != CallPhase.idle && phase != CallPhase.ended;
    await ref.read(callProvider.notifier).endForTransfer();
    if (!mounted) return;
    ref.read(groupCallProvider.notifier).acceptIncoming(call);
    if (inCall) {
      nav.pushReplacement(groupCallRoute());
    } else {
      nav.push(groupCallRoute());
    }
  }

  @override
  void dispose() {
    _kitSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Presence: online while the app is in the foreground.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final uid = ref.read(uidProvider);
    if (uid == null) return;
    final repo = ref.read(userRepositoryProvider);
    if (state == AppLifecycleState.resumed) {
      repo.setOnline(uid, true).catchError((_) {});
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      repo.setOnline(uid, false).catchError((_) {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final index = ref.watch(navIndexProvider);

    // Ring when somebody calls me (while the app is open).
    ref.listen<CallInfo?>(incomingCallProvider, (prev, call) {
      if (call == null || call.id == _shownCallId) return;
      // The person I am talking to added someone: move my call into the
      // group call automatically instead of ringing.
      if (call.transferFrom != null &&
          call.transferFrom == ref.read(callProvider.notifier).lastCallId) {
        _shownCallId = call.id;
        _joinTransferred(call);
        return;
      }
      if (ref.read(callProvider).phase != CallPhase.idle ||
          ref.read(groupCallProvider).phase != CallPhase.idle) {
        return; // busy
      }
      if (_kitHandled.contains(call.id)) return; // already answered natively
      _shownCallId = call.id;
      // The app is in front now: stop the native ringer, Flutter UI takes over.
      FlutterCallkitIncoming.endCall(call.id).catchError((_) {});
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => IncomingCallScreen(call: call),
        ),
      );
    });

    const pages = <Widget>[
      ChatListScreen(),
      CallsScreen(),
      ContactsScreen(),
      ProfileScreen(),
    ];

    final requests = ref.watch(incomingRequestsProvider).length;
    final unread = ref
        .watch(chatListProvider)
        .fold<int>(0, (sum, c) => sum + c.unread);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: IndexedStack(index: index, children: pages),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          boxShadow: [
            BoxShadow(
              color: Color(0x120F1B2D),
              blurRadius: 16,
              offset: Offset(0, -4),
            ),
          ],
        ),
        child: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: ref.read(navIndexProvider.notifier).set,
          destinations: [
            NavigationDestination(
              icon: Badge(
                isLabelVisible: unread > 0,
                label: Text(unread > 99 ? '99+' : '$unread'),
                backgroundColor: AppColors.primary,
                child: const Icon(Icons.chat_bubble_outline_rounded),
              ),
              selectedIcon: Badge(
                isLabelVisible: unread > 0,
                label: Text(unread > 99 ? '99+' : '$unread'),
                backgroundColor: AppColors.primary,
                child: const Icon(Icons.chat_bubble_rounded),
              ),
              label: 'Chats',
            ),
            const NavigationDestination(
              icon: Icon(Icons.call_outlined),
              selectedIcon: Icon(Icons.call_rounded),
              label: 'Calls',
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: requests > 0,
                label: Text('$requests'),
                backgroundColor: AppColors.danger,
                child: const Icon(Icons.people_outline_rounded),
              ),
              selectedIcon: Badge(
                isLabelVisible: requests > 0,
                label: Text('$requests'),
                backgroundColor: AppColors.danger,
                child: const Icon(Icons.people_rounded),
              ),
              label: 'People',
            ),
            const NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}
