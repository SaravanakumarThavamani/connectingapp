import 'package:connectingapp/const/color_constant.dart';
import 'package:connectingapp/const/common_text_widget.dart';
import 'package:connectingapp/const/size_constant.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Header used by the tab screens: brand gradient with rounded bottom corners,
/// big white title, optional subtitle (counts), actions on the right and an
/// optional search field.
class TabHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final ValueChanged<String>? onSearch;
  final String searchHint;
  final Widget? trailing;
  const TabHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onSearch,
    this.searchHint = 'Search',
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(context.sw(14));
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: c, width: w),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.fromLTRB(
          context.sw(20),
          MediaQuery.paddingOf(context).top + context.sh(8),
          context.sw(8),
          context.sh(onSearch != null ? 16 : 14),
        ),
        decoration: const BoxDecoration(
          gradient: AppColors.gradient,
          borderRadius: BorderRadius.only(
            bottomLeft: Radius.circular(28),
            bottomRight: Radius.circular(28),
          ),
          boxShadow: AppShadows.soft,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: context.sh(56),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppText(
                          title,
                          size: 26,
                          weight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -0.6,
                          maxLines: 1,
                        ),
                        if (subtitle != null)
                          AppText(
                            subtitle,
                            size: 12,
                            color: Colors.white70,
                            maxLines: 1,
                          ),
                      ],
                    ),
                  ),
                  if (trailing != null) trailing!,
                ],
              ),
            ),
            if (onSearch != null) ...[
              SizedBox(height: context.sh(8)),
              Padding(
                padding: EdgeInsets.only(right: context.sw(12)),
                child: TextField(
                  onChanged: onSearch,
                  style: const TextStyle(color: Colors.white, fontSize: 15),
                  cursorColor: Colors.white,
                  decoration: InputDecoration(
                    hintText: searchHint,
                    hintStyle: const TextStyle(color: Colors.white70),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: Colors.white70,
                    ),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.16),
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      vertical: context.sh(12),
                    ),
                    border: border(Colors.transparent),
                    enabledBorder: border(Colors.transparent),
                    focusedBorder: border(Colors.white54, 1.2),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// App bar for pushed screens (edit profile, change password, ...): the same
/// brand gradient as [TabHeader], white title and back arrow.
PreferredSizeWidget gradientAppBar(
  String title, {
  List<Widget>? actions,
}) {
  return AppBar(
    backgroundColor: AppColors.primaryDark,
    foregroundColor: Colors.white,
    elevation: 0,
    systemOverlayStyle: SystemUiOverlayStyle.light,
    flexibleSpace: Container(
      decoration: const BoxDecoration(gradient: AppColors.gradient),
    ),
    title: Text(
      title,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
    ),
    actions: actions,
  );
}

/// Centers [child] on the screen (vertically and horizontally). When the
/// content is taller than the screen (keyboard open, small phone) it scrolls.
class CenteredScroll extends StatelessWidget {
  final Widget child;
  const CenteredScroll({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final pad = context.sw(16);
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.all(pad),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: (box.maxHeight - pad * 2).clamp(0.0, double.infinity),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Round translucent icon button for use inside [TabHeader.trailing].
class HeaderIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  const HeaderIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(right: context.sw(4)),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, size: 22),
        style: IconButton.styleFrom(
          backgroundColor: Colors.white.withValues(alpha: 0.16),
          foregroundColor: Colors.white,
        ),
      ),
    );
  }
}

/// Rounded white card used for list rows (chats, calls, people). Gives every
/// list the same look and a small gap below each row.
class ListCard extends StatelessWidget {
  final Widget child;
  const ListCard({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: context.sh(8)),
      child: Material(
        color: AppColors.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(context.sw(16)),
          side: const BorderSide(color: AppColors.outline),
        ),
        child: child,
      ),
    );
  }
}

/// Friendly empty state: icon, one-line title, one-line hint.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String hint;
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.hint,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: context.sw(40)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: context.sw(92),
              height: context.sw(92),
              decoration: const BoxDecoration(
                color: AppColors.primarySoft,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Container(
                  width: context.sw(64),
                  height: context.sw(64),
                  decoration: const BoxDecoration(
                    color: AppColors.surface,
                    shape: BoxShape.circle,
                    boxShadow: AppShadows.soft,
                  ),
                  child: Icon(
                    icon,
                    size: context.sw(30),
                    color: AppColors.primary,
                  ),
                ),
              ),
            ),
            SizedBox(height: context.sh(18)),
            AppText(
              title,
              size: 17,
              weight: FontWeight.w700,
              color: AppColors.text,
              align: TextAlign.center,
            ),
            SizedBox(height: context.sh(6)),
            AppText(
              hint,
              size: 14,
              color: AppColors.textSecondary,
              align: TextAlign.center,
              height: 1.4,
            ),
          ],
        ),
      ),
    );
  }
}
