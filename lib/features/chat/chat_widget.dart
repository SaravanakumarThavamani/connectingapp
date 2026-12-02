import 'package:connectingapp/const/color_constant.dart';
import 'package:connectingapp/const/common_text_widget.dart';
import 'package:connectingapp/const/size_constant.dart';
import 'package:connectingapp/core/image_codec.dart';
import 'package:connectingapp/core/user_repository.dart';
import 'package:connectingapp/features/chat/chat_provider.dart';
import 'package:flutter/material.dart';

/// Generic avatar: network photo when available, coloured initials otherwise.
class Avatar extends StatelessWidget {
  final String name;
  final String? photoUrl;
  final double size;
  const Avatar({super.key, required this.name, this.photoUrl, this.size = 44});

  @override
  Widget build(BuildContext context) {
    final d = context.sw(size);
    final colors = avatarColors(name);
    final hasPhoto = photoUrl != null && photoUrl!.isNotEmpty;
    return Container(
      width: d,
      height: d,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors[0],
        shape: BoxShape.circle,
        image: hasPhoto
            ? DecorationImage(
                image: imageProviderFor(photoUrl!),
                fit: BoxFit.cover,
              )
            : null,
      ),
      child: hasPhoto
          ? null
          : AppText(
              initialsOf(name),
              size: size * 0.32,
              weight: FontWeight.w600,
              color: colors[1],
            ),
    );
  }
}

class ChatAvatar extends StatelessWidget {
  final Chat chat;
  final double size;
  const ChatAvatar({super.key, required this.chat, this.size = 44});

  @override
  Widget build(BuildContext context) =>
      Avatar(name: chat.name, photoUrl: chat.photoUrl, size: size);
}

/// Round call-control button used on voice + video screens.
class CallButton extends StatelessWidget {
  final IconData icon;
  final String? label;
  final VoidCallback onTap;
  final Color? color;
  final bool active;
  final double size;

  const CallButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.label,
    this.color,
    this.active = false,
    this.size = 54,
  });

  @override
  Widget build(BuildContext context) {
    final d = context.sw(size);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: d,
            height: d,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color:
                  color ??
                  (active ? Colors.white : Colors.white.withValues(alpha: 0.16)),
            ),
            child: Icon(
              icon,
              size: d * 0.44,
              color: active ? AppColors.primaryDark : Colors.white,
            ),
          ),
        ),
        if (label != null) ...[
          SizedBox(height: context.sh(6)),
          AppText(label!, size: 11, color: Colors.white70),
        ],
      ],
    );
  }
}
