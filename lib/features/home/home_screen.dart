import 'package:connectingapp/const/color_constant.dart';
import 'package:connectingapp/core/providers.dart';
import 'package:connectingapp/core/user_repository.dart';
import 'package:connectingapp/features/calls/calls_screen.dart';
import 'package:connectingapp/features/chat/call_provider.dart';
import 'package:connectingapp/features/chat/chat_list.dart';
import 'package:connectingapp/features/chat/chat_provider.dart';
import 'package:connectingapp/features/chat/incoming_call_screen.dart';
import 'package:connectingapp/features/contacts/contacts_screen.dart';
import 'package:connectingapp/features/profile/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class MainScreen extends ConsumerStatefulWidget {
  const MainScreen({super.key});

  @override
  ConsumerState<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends ConsumerState<MainScreen>
    with WidgetsBindingObserver {
  String? _shownCallId; // avoid showing the same incoming call twice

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
    });
  }

  @override
  void dispose() {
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
      if (ref.read(callProvider).phase != CallPhase.idle) return; // busy
      _shownCallId = call.id;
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

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: IndexedStack(index: index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: ref.read(navIndexProvider.notifier).set,
        backgroundColor: Colors.white,
        indicatorColor: AppColors.primary.withOpacity(0.12),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline_rounded),
            selectedIcon: Icon(
              Icons.chat_bubble_rounded,
              color: AppColors.primary,
            ),
            label: 'Chats',
          ),
          NavigationDestination(
            icon: Icon(Icons.call_outlined),
            selectedIcon: Icon(Icons.call_rounded, color: AppColors.primary),
            label: 'Calls',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline_rounded),
            selectedIcon: Icon(Icons.people_rounded, color: AppColors.primary),
            label: 'Contacts',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded, color: AppColors.primary),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
