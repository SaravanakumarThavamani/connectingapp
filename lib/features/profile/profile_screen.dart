import 'dart:io';

import 'package:connectingapp/const/color_constant.dart';
import 'package:connectingapp/const/common_text_widget.dart';
import 'package:connectingapp/const/gradient_header.dart';
import 'package:connectingapp/const/size_constant.dart';
import 'package:connectingapp/core/auth_repository.dart';
import 'package:connectingapp/core/providers.dart';
import 'package:connectingapp/core/user_repository.dart';
import 'package:connectingapp/features/auth/prompt_dialog.dart';
import 'package:connectingapp/features/chat/chat_provider.dart';
import 'package:connectingapp/features/chat/chat_widget.dart';
import 'package:connectingapp/features/contacts/contacts_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  void _snack(BuildContext context, String msg) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _changePhoto(BuildContext context, WidgetRef ref) async {
    final uid = ref.read(uidProvider);
    if (uid == null) return;
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 60,
      maxWidth: 256,
      maxHeight: 256,
    );
    if (picked == null) return;
    try {
      await ref
          .read(userRepositoryProvider)
          .uploadAvatar(uid, File(picked.path));
      _snack(context, 'Profile photo updated');
    } catch (_) {
      _snack(context, 'Could not upload the photo');
    }
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref, {
    required String title,
    required String initial,
    required bool isName,
  }) async {
    final uid = ref.read(uidProvider);
    if (uid == null) return;
    final value = await showTextPrompt(
      context,
      title: title,
      initial: initial,
      keyboardType: isName ? TextInputType.name : TextInputType.phone,
    );
    if (value == null || value.isEmpty || value == initial) return;
    if (isName && value.length < 2) {
      _snack(context, 'Name is too short');
      return;
    }
    try {
      final repo = ref.read(userRepositoryProvider);
      await repo.updateProfile(
        uid,
        name: isName ? value : null,
        phone: isName ? null : value,
      );
      if (isName) {
        await ref.read(firebaseAuthProvider).currentUser?.updateDisplayName(value);
      }
      _snack(context, 'Saved');
    } catch (_) {
      _snack(context, 'Could not save changes');
    }
  }

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Log out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    // clear per-session UI state so the next account starts fresh
    ref.read(navIndexProvider.notifier).set(0);
    ref.read(chatSearchProvider.notifier).set('');
    ref.read(contactSearchProvider.notifier).set('');
    await ref.read(authRepositoryProvider).signOut();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);

    return Column(
      children: [
        const TabHeader(title: 'Profile'),
        Expanded(
          child: user == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: EdgeInsets.all(context.sw(20)),
                  children: [
                    Center(
                      child: GestureDetector(
                        onTap: () => _changePhoto(context, ref),
                        child: Stack(
                          children: [
                            Avatar(
                              name: user.name,
                              photoUrl: user.photoUrl,
                              size: 100,
                            ),
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: const BoxDecoration(
                                  color: AppColors.primary,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.camera_alt_rounded,
                                  size: 16,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: context.sh(24)),
                    _InfoTile(
                      icon: Icons.person_outline_rounded,
                      label: 'Name',
                      value: user.name,
                      onEdit: () => _edit(
                        context,
                        ref,
                        title: 'Edit name',
                        initial: user.name,
                        isName: true,
                      ),
                    ),
                    _InfoTile(
                      icon: Icons.email_outlined,
                      label: 'Email',
                      value: user.email.isEmpty ? '—' : user.email,
                    ),
                    _InfoTile(
                      icon: Icons.phone_outlined,
                      label: 'Phone',
                      value: user.phone.isEmpty ? '—' : user.phone,
                      onEdit: () => _edit(
                        context,
                        ref,
                        title: 'Edit phone',
                        initial: user.phone,
                        isName: false,
                      ),
                    ),
                    SizedBox(height: context.sh(24)),
                    SizedBox(
                      height: context.sh(50),
                      child: OutlinedButton.icon(
                        onPressed: () => _logout(context, ref),
                        icon: const Icon(
                          Icons.logout_rounded,
                          color: AppColors.danger,
                        ),
                        label: const AppText(
                          'Log out',
                          size: 15,
                          weight: FontWeight.w600,
                          color: AppColors.danger,
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: AppColors.danger),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(context.sw(14)),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _InfoTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onEdit;
  const _InfoTile({
    required this.icon,
    required this.label,
    required this.value,
    this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(bottom: context.sh(10)),
      padding: EdgeInsets.symmetric(
        horizontal: context.sw(14),
        vertical: context.sh(10),
      ),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(context.sw(14)),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.primary),
          SizedBox(width: context.sw(12)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(label, size: 12, color: AppColors.textSecondary),
                AppText(value, size: 15, color: AppColors.text),
              ],
            ),
          ),
          if (onEdit != null)
            IconButton(
              icon: const Icon(Icons.edit_outlined, size: 20),
              onPressed: onEdit,
            ),
        ],
      ),
    );
  }
}
