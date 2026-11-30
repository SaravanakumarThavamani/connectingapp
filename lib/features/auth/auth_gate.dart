import 'package:connectingapp/const/color_constant.dart';
import 'package:connectingapp/core/providers.dart';
import 'package:connectingapp/features/auth/login/login_screen.dart';
import 'package:connectingapp/features/home/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Shows Login when signed out and the app when signed in.
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authStateProvider);
    return auth.when(
      loading: () => const Scaffold(
        backgroundColor: AppColors.bg,
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Scaffold(
        body: Center(child: Text('Could not start the app.\n$e')),
      ),
      data: (user) => user == null ? const LoginScreen() : const MainScreen(),
    );
  }
}
