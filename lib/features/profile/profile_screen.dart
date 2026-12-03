import 'package:connectingapp/const/app_dialog.dart';
import 'package:connectingapp/const/color_constant.dart';
import 'package:connectingapp/const/common_text_widget.dart';
import 'package:connectingapp/const/size_constant.dart';
import 'package:connectingapp/core/auth_repository.dart';
import 'package:connectingapp/core/friend_repository.dart';
import 'package:connectingapp/core/providers.dart';
import 'package:connectingapp/core/user_repository.dart';
import 'package:connectingapp/features/chat/chat_provider.dart';
import 'package:connectingapp/features/chat/chat_widget.dart';
import 'package:connectingapp/features/contacts/contacts_screen.dart';
import 'package:connectingapp/features/profile/change_password_screen.dart';
import 'package:connectingapp/features/profile/edit_profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec', //
];

String _fmtDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';
String _fmtMonth(DateTime d) => '${_months[d.month - 1]} ${d.year}';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  // ------------------------------------------------------------ actions
  void _snack(BuildContext context, String msg) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  void _openEdit(BuildContext context, [ProfileField? focus]) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => EditProfileScreen(focus: focus)),
    );
  }

  void _changePassword(BuildContext context, WidgetRef ref, AppUser user) {
    final auth = ref.read(firebaseAuthProvider).currentUser;
    final hasPassword =
        auth?.providerData.any((p) => p.providerId == 'password') ?? false;
    if (!hasPassword) {
      _snack(
        context,
        'You signed in with Google or phone, so there is no password to change.',
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ChangePasswordScreen(email: auth?.email ?? user.email),
      ),
    );
  }

  // -------------------------------------------------------------- build
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final friends = ref.watch(friendIdsProvider).length;

    if (user == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final hasPhoto = user.photoUrl != null && user.photoUrl!.isNotEmpty;
    final checks = <bool>[
      true, // name is always set
      hasPhoto,
      user.bio.isNotEmpty,
      user.location.isNotEmpty,
      user.birthday != null,
    ];
    final done = checks.where((c) => c).length;
    final percent = done / checks.length;

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _Header(
          user: user,
          onPhoto: () => showPhotoSheet(context, ref, user),
          onEdit: () => _openEdit(context),
        ),
        Transform.translate(
          offset: Offset(0, -context.sh(28)),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: context.sw(16)),
            child: Column(
              children: [
                _StatsCard(
                  friends: friends,
                  since: user.createdAt == null
                      ? '—'
                      : _fmtMonth(user.createdAt!),
                  percent: percent,
                ),
                if (percent < 1) ...[
                  SizedBox(height: context.sh(14)),
                  _CompleteCard(
                    percent: percent,
                    hint: !hasPhoto
                        ? 'Add a profile photo so friends recognise you.'
                        : user.bio.isEmpty
                        ? 'Write a short about so friends know you better.'
                        : user.location.isEmpty
                        ? 'Add your location.'
                        : 'Add your birthday.',
                  ),
                ],
                SizedBox(height: context.sh(14)),
                _Section(
                  title: 'About',
                  children: [
                    _InfoRow(
                      icon: Icons.info_outline_rounded,
                      label: 'About me',
                      value: user.bio,
                      placeholder: 'Add a short bio',
                      onTap: () => _openEdit(context, ProfileField.bio),
                    ),
                  ],
                ),
                SizedBox(height: context.sh(14)),
                _Section(
                  title: 'Personal info',
                  children: [
                    _InfoRow(
                      icon: Icons.person_outline_rounded,
                      label: 'Name',
                      value: user.name,
                      onTap: () => _openEdit(context, ProfileField.name),
                    ),
                    _InfoRow(
                      icon: Icons.email_outlined,
                      label: 'Email',
                      value: user.email,
                      placeholder: '—',
                      locked: true,
                    ),
                    _InfoRow(
                      icon: Icons.location_on_outlined,
                      label: 'Location',
                      value: user.location,
                      placeholder: 'Add your city',
                      onTap: () => _openEdit(context, ProfileField.location),
                    ),
                    _InfoRow(
                      icon: Icons.cake_outlined,
                      label: 'Birthday',
                      value: user.birthday == null
                          ? ''
                          : _fmtDate(user.birthday!),
                      placeholder: 'Add your birthday',
                      onTap: () => _openEdit(context, ProfileField.birthday),
                    ),
                  ],
                ),
                SizedBox(height: context.sh(14)),
                _Section(
                  title: 'Account',
                  children: [
                    _InfoRow(
                      icon: Icons.lock_outline_rounded,
                      label: 'Password',
                      value: 'Change password',
                      onTap: () => _changePassword(context, ref, user),
                    ),

                    // _InfoRow(
                    //   icon: Icons.info_rounded,
                    //   label: 'About',
                    //   value: 'ChatCall 1.0.0',
                    //   onTap: () => showAboutDialog(
                    //     context: context,
                    //     applicationName: 'ChatCall',
                    //     applicationVersion: '1.0.0',
                    //     applicationIcon: const Icon(
                    //       Icons.forum_rounded,
                    //       color: AppColors.primary,
                    //       size: 36,
                    //     ),
                    //     children: const [
                    //       Text('Chat, voice and video calls with your friends.'),
                    //     ],
                    //   ),
                    // ),
                  ],
                ),
                SizedBox(height: context.sh(20)),
                const _LogoutButton(),
                SizedBox(height: context.sh(24)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _LogoutButton extends ConsumerStatefulWidget {
  const _LogoutButton();

  @override
  ConsumerState<_LogoutButton> createState() => _LogoutButtonState();
}

class _LogoutButtonState extends ConsumerState<_LogoutButton> {
  bool _loading = false;

  Future<void> _logout() async {
    final ok = await showAppConfirm(
      context,
      title: 'Log out?',
      message: 'You will stop receiving messages and calls on this phone.',
      confirmLabel: 'Log out',
      icon: Icons.logout_rounded,
      danger: true,
    );
    if (!ok || !mounted) return;

    setState(() => _loading = true);
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      // clear per-session UI state so the next account starts fresh
      ref.read(navIndexProvider.notifier).set(0);
      ref.read(chatSearchProvider.notifier).set('');
      ref.read(contactSearchProvider.notifier).set('');
      await ref.read(authRepositoryProvider).signOut();
      // AuthGate now shows the login screen; drop anything left on top.
      nav.popUntil((r) => r.isFirst);
    } catch (_) {
      if (mounted) setState(() => _loading = false);
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not log out. Please try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: context.sh(52),
      child: OutlinedButton(
        onPressed: _loading ? null : _logout,
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.surface,
          side: BorderSide(color: AppColors.danger.withValues(alpha: 0.5)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(context.sw(16)),
          ),
        ),
        child: _loading
            ? Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: AppColors.danger,
                    ),
                  ),
                  SizedBox(width: context.sw(10)),
                  const AppText(
                    'Logging out…',
                    size: 15,
                    weight: FontWeight.w700,
                    color: AppColors.danger,
                  ),
                ],
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.logout_rounded, color: AppColors.danger),
                  SizedBox(width: context.sw(8)),
                  const AppText(
                    'Log out',
                    size: 15,
                    weight: FontWeight.w700,
                    color: AppColors.danger,
                  ),
                ],
              ),
      ),
    );
  }
}

// ================================================================ widgets
class _Header extends StatelessWidget {
  final AppUser user;
  final VoidCallback onPhoto;
  final VoidCallback onEdit;
  const _Header({
    required this.user,
    required this.onPhoto,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        context.sw(20),
        MediaQuery.paddingOf(context).top + context.sh(14),
        context.sw(20),
        context.sh(52),
      ),
      decoration: const BoxDecoration(
        gradient: AppColors.gradient,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(36),
          bottomRight: Radius.circular(36),
        ),
      ),
      child: Column(
        children: [
          const Align(
            alignment: Alignment.centerLeft,
            child: AppText(
              'Profile',
              size: 24,
              weight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: -0.5,
            ),
          ),
          SizedBox(height: context.sh(18)),
          GestureDetector(
            onTap: onPhoto,
            child: Stack(
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: AppShadows.card,
                  ),
                  child: Avatar(
                    name: user.name,
                    photoUrl: user.photoUrl,
                    size: 104,
                  ),
                ),
                Positioned(
                  right: 2,
                  bottom: 2,
                  child: Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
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
          SizedBox(height: context.sh(14)),
          AppText(
            user.name,
            size: 22,
            weight: FontWeight.w800,
            color: Colors.white,
            letterSpacing: -0.4,
            maxLines: 1,
          ),
          SizedBox(height: context.sh(4)),
          AppText(
            user.email.isEmpty ? '' : user.email,
            size: 14,
            color: Colors.white70,
            maxLines: 1,
          ),
          if (user.bio.isNotEmpty) ...[
            SizedBox(height: context.sh(10)),
            AppText(
              user.bio,
              size: 13,
              color: Colors.white,
              align: TextAlign.center,
              height: 1.4,
              maxLines: 2,
            ),
          ],
          SizedBox(height: context.sh(14)),
          OutlinedButton.icon(
            onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined, size: 18, color: Colors.white),
            label: const AppText(
              'Edit profile',
              size: 13,
              weight: FontWeight.w700,
              color: Colors.white,
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Colors.white54),
              backgroundColor: Colors.white.withValues(alpha: 0.12),
              shape: const StadiumBorder(),
              padding: EdgeInsets.symmetric(
                horizontal: context.sw(18),
                vertical: context.sh(8),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatsCard extends StatelessWidget {
  final int friends;
  final String since;
  final double percent;
  const _StatsCard({
    required this.friends,
    required this.since,
    required this.percent,
  });

  @override
  Widget build(BuildContext context) {
    Widget stat(IconData icon, String value, String label) => Expanded(
      child: Column(
        children: [
          Icon(icon, color: AppColors.primary, size: context.sw(22)),
          SizedBox(height: context.sh(6)),
          AppText(
            value,
            size: 16,
            weight: FontWeight.w800,
            color: AppColors.text,
            maxLines: 1,
          ),
          SizedBox(height: context.sh(2)),
          AppText(label, size: 12, color: AppColors.textSecondary),
        ],
      ),
    );

    return Container(
      padding: EdgeInsets.symmetric(vertical: context.sh(16)),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(context.sw(20)),
        boxShadow: AppShadows.card,
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            stat(Icons.people_alt_rounded, '$friends', 'Friends'),
            const VerticalDivider(),
            stat(Icons.calendar_month_rounded, since, 'Member since'),
            const VerticalDivider(),
            stat(
              Icons.verified_rounded,
              '${(percent * 100).round()}%',
              'Complete',
            ),
          ],
        ),
      ),
    );
  }
}

class _CompleteCard extends StatelessWidget {
  final double percent;
  final String hint;
  const _CompleteCard({required this.percent, required this.hint});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(context.sw(16)),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(context.sw(18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AppText(
            'Complete your profile',
            size: 14,
            weight: FontWeight.w700,
            color: AppColors.primaryDark,
          ),
          SizedBox(height: context.sh(4)),
          AppText(hint, size: 13, color: AppColors.textSecondary, height: 1.35),
          SizedBox(height: context.sh(12)),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: percent,
              minHeight: context.sh(8),
              backgroundColor: Colors.white,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _Section({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        rows.add(Divider(indent: context.sw(64), endIndent: context.sw(12)));
      }
      rows.add(children[i]);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(left: context.sw(4), bottom: context.sh(8)),
          child: AppText(
            title.toUpperCase(),
            size: 12,
            weight: FontWeight.w700,
            color: AppColors.textSecondary,
            letterSpacing: 0.8,
          ),
        ),
        Material(
          color: AppColors.surface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(context.sw(18)),
            side: const BorderSide(color: AppColors.outline),
          ),
          child: Column(children: rows),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String placeholder;
  final bool locked;
  final VoidCallback? onTap;
  final VoidCallback? onClear;
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.placeholder = '—',
    this.locked = false,
    this.onTap,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final empty = value.isEmpty;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: context.sw(14),
          vertical: context.sh(12),
        ),
        child: Row(
          children: [
            Container(
              width: context.sw(38),
              height: context.sw(38),
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(context.sw(12)),
              ),
              child: Icon(icon, size: context.sw(20), color: AppColors.primary),
            ),
            SizedBox(width: context.sw(12)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(label, size: 12, color: AppColors.textSecondary),
                  SizedBox(height: context.sh(2)),
                  AppText(
                    empty ? placeholder : value,
                    size: 15,
                    weight: empty ? FontWeight.w400 : FontWeight.w600,
                    color: empty ? AppColors.hint : AppColors.text,
                    height: 1.3,
                  ),
                ],
              ),
            ),
            if (onClear != null)
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Remove',
                icon: const Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: AppColors.hint,
                ),
                onPressed: onClear,
              ),
            if (locked)
              const Icon(
                Icons.lock_outline_rounded,
                size: 16,
                color: AppColors.hint,
              )
            else if (onTap != null)
              const Icon(Icons.chevron_right_rounded, color: AppColors.hint),
          ],
        ),
      ),
    );
  }
}
