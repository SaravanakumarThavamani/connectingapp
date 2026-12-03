import 'dart:io';

import 'package:connectingapp/const/app_dialog.dart';
import 'package:connectingapp/const/app_button.dart';
import 'package:connectingapp/const/color_constant.dart';
import 'package:connectingapp/const/common_text_widget.dart';
import 'package:connectingapp/const/gradient_header.dart';
import 'package:connectingapp/const/size_constant.dart';
import 'package:connectingapp/core/providers.dart';
import 'package:connectingapp/core/user_repository.dart';
import 'package:connectingapp/features/chat/chat_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

enum ProfileField { name, bio, location, birthday }

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec', //
];
String _fmtDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

void _snack(BuildContext context, String msg) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

/// Photo options (gallery / camera / remove). Photo changes are saved at once.
Future<void> showPhotoSheet(
  BuildContext context,
  WidgetRef ref,
  AppUser user,
) async {
  final hasPhoto = user.photoUrl != null && user.photoUrl!.isNotEmpty;
  final choice = await showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Choose from gallery'),
            onTap: () => Navigator.pop(ctx, 'gallery'),
          ),
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Take a photo'),
            onTap: () => Navigator.pop(ctx, 'camera'),
          ),
          if (hasPhoto)
            ListTile(
              leading: const Icon(
                Icons.delete_outline_rounded,
                color: AppColors.danger,
              ),
              title: const Text(
                'Remove photo',
                style: TextStyle(color: AppColors.danger),
              ),
              onTap: () => Navigator.pop(ctx, 'remove'),
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (choice == null || !context.mounted) return;

  final uid = ref.read(uidProvider);
  if (uid == null) return;
  final repo = ref.read(userRepositoryProvider);

  try {
    if (choice == 'remove') {
      await repo.removeAvatar(uid);
      _snack(context, 'Profile photo removed');
      return;
    }
    final picked = await ImagePicker().pickImage(
      source: choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
      imageQuality: 60,
      maxWidth: 256,
      maxHeight: 256,
    );
    if (picked == null) return;
    await repo.uploadAvatar(uid, File(picked.path));
    _snack(context, 'Profile photo updated');
  } catch (_) {
    _snack(context, 'Could not update the photo');
  }
}

/// Full-screen profile editor (replaces the old one-field pop-up dialogs).
class EditProfileScreen extends ConsumerStatefulWidget {
  final ProfileField? focus;
  const EditProfileScreen({super.key, this.focus});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  late final TextEditingController _name;
  late final TextEditingController _bio;
  late final TextEditingController _location;
  late final String _initName, _initBio, _initLocation;
  late final DateTime? _initBirthday;
  DateTime? _birthday;
  bool _saving = false;
  String? _nameErr;

  @override
  void initState() {
    super.initState();
    final u = ref.read(currentUserProvider);
    _initName = u?.name ?? '';
    _initBio = u?.bio ?? '';
    _initLocation = u?.location ?? '';
    _initBirthday = u?.birthday;
    _birthday = _initBirthday;
    _name = TextEditingController(text: _initName);
    _bio = TextEditingController(text: _initBio);
    _location = TextEditingController(text: _initLocation);
    if (widget.focus == ProfileField.birthday) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _pickBirthday());
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _bio.dispose();
    _location.dispose();
    super.dispose();
  }

  bool get _dirty =>
      _name.text.trim() != _initName ||
      _bio.text.trim() != _initBio ||
      _location.text.trim() != _initLocation ||
      _birthday != _initBirthday;

  Future<void> _pickBirthday() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthday ?? DateTime(now.year - 20, now.month, now.day),
      firstDate: DateTime(1900),
      lastDate: now,
      helpText: 'Select your birthday',
    );
    if (picked != null && mounted) setState(() => _birthday = picked);
  }

  Future<void> _save() async {
    final uid = ref.read(uidProvider);
    if (uid == null) return;
    final name = _name.text.trim();
    if (name.length < 2) {
      setState(() => _nameErr = 'Name is too short');
      return;
    }
    setState(() => _saving = true);
    try {
      final repo = ref.read(userRepositoryProvider);
      await repo.updateProfile(
        uid,
        name: name,
        bio: _bio.text,
        location: _location.text,
        birthday: _birthday,
      );
      if (_birthday == null && _initBirthday != null) {
        await repo.clearBirthday(uid);
      }
      if (name != _initName) {
        await ref
            .read(firebaseAuthProvider)
            .currentUser
            ?.updateDisplayName(name);
      }
      if (!mounted) return;
      _snack(context, 'Profile saved');
      Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      _snack(context, 'Could not save changes');
    }
  }

  Future<bool> _confirmDiscard() => showAppConfirm(
    context,
    title: 'Discard changes?',
    message: 'Your edits have not been saved.',
    confirmLabel: 'Discard',
    cancelLabel: 'Keep editing',
    icon: Icons.edit_off_outlined,
    danger: true,
  );

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final dirty = _dirty;

    return PopScope(
      canPop: !dirty || _saving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmDiscard() && mounted) Navigator.pop(context);
      },
      child: Scaffold(
        backgroundColor: AppColors.bg,
        appBar: gradientAppBar(
          'Edit profile',
          actions: [
            TextButton(
              onPressed: dirty && !_saving ? _save : null,
              child: Text(
                'Save',
                style: TextStyle(
                  color: dirty ? Colors.white : Colors.white38,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
            SizedBox(width: context.sw(4)),
          ],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.all(context.sw(16)),
            child: Column(
              children: [
                // ---- photo
                GestureDetector(
                  onTap: () => showPhotoSheet(context, ref, user),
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
                TextButton(
                  onPressed: () => showPhotoSheet(context, ref, user),
                  child: const AppText(
                    'Change photo',
                    size: 13,
                    weight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                SizedBox(height: context.sh(8)),
                // ---- fields
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(context.sw(18)),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(context.sw(20)),
                    boxShadow: AppShadows.card,
                  ),
                  child: Column(
                    children: [
                      AppTextFormField(
                        controller: _name,
                        label: 'Full name',
                        hint: 'Your full name',
                        prefixIconData: Icons.person_outline_rounded,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        maxLength: 40,
                        autofocus: widget.focus == ProfileField.name,
                        errorText: _nameErr,
                        onChanged: (_) => setState(() => _nameErr = null),
                      ),
                      SizedBox(height: context.sh(15)),
                      AppTextFormField(
                        controller: _bio,
                        label: 'About me',
                        hint: 'Tell your friends a little about yourself',
                        prefixIconData: Icons.info_outline_rounded,
                        textCapitalization: TextCapitalization.sentences,
                        maxLength: 140,
                        maxLines: 3,
                        minLines: 2,
                        autofocus: widget.focus == ProfileField.bio,
                        onChanged: (_) => setState(() {}),
                      ),
                      SizedBox(height: context.sh(15)),
                      AppTextFormField(
                        controller: _location,
                        label: 'Location',
                        hint: 'City, Country',
                        prefixIconData: Icons.location_on_outlined,
                        textCapitalization: TextCapitalization.words,
                        maxLength: 60,
                        autofocus: widget.focus == ProfileField.location,
                        onChanged: (_) => setState(() {}),
                      ),
                      SizedBox(height: context.sh(15)),
                      AppTextFormField(
                        key: ValueKey(_birthday),
                        label: 'Birthday',
                        hint: 'Add your birthday',
                        initialValue: _birthday == null
                            ? ''
                            : _fmtDate(_birthday!),
                        prefixIconData: Icons.cake_outlined,
                        readOnly: true,
                        onTap: _pickBirthday,
                        suffixIcon: _birthday == null
                            ? null
                            : IconButton(
                                tooltip: 'Remove birthday',
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () =>
                                    setState(() => _birthday = null),
                              ),
                      ),

                      // SizedBox(height: context.sh(16)),
                      // AppTextFormField(
                      //   key: ValueKey('email-${user.email}'),
                      //   label: 'Email',
                      //   initialValue: user.email,
                      //   prefixIconData: Icons.email_outlined,
                      //   suffixIcon: const Icon(
                      //     Icons.lock_outline_rounded,
                      //     size: 16,
                      //     color: AppColors.hint,
                      //   ),
                      //   readOnly: true,
                      //   enabled: false,
                      // ),
                    ],
                  ),
                ),
                SizedBox(height: context.sh(20)),
                AppButton(
                  label: 'Save changes',
                  icon: Icons.check_rounded,
                  loading: _saving,
                  onPressed: dirty ? _save : null,
                ),
                SizedBox(height: context.sh(12)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
