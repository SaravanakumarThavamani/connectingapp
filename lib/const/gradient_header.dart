import 'package:connectingapp/const/color_constant.dart';
import 'package:connectingapp/const/common_text_widget.dart';
import 'package:connectingapp/const/size_constant.dart';
import 'package:flutter/material.dart';

/// Header used by the tab screens: large left-aligned title, optional actions
/// on the right and an optional search field. White, with a hairline below.
class TabHeader extends StatelessWidget {
  final String title;
  final ValueChanged<String>? onSearch;
  final String searchHint;
  final Widget? trailing;
  const TabHeader({
    super.key,
    required this.title,
    this.onSearch,
    this.searchHint = 'Search',
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        context.sw(20),
        MediaQuery.paddingOf(context).top + context.sh(10),
        context.sw(12),
        context.sh(12),
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.outline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: context.sh(48),
            child: Row(
              children: [
                Expanded(
                  child: AppText(
                    title,
                    size: 28,
                    weight: FontWeight.w700,
                    color: AppColors.text,
                    letterSpacing: -0.6,
                    maxLines: 1,
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
          ),
          if (onSearch != null) ...[
            SizedBox(height: context.sh(6)),
            Padding(
              padding: EdgeInsets.only(right: context.sw(8)),
              child: TextField(
                onChanged: onSearch,
                style: const TextStyle(color: AppColors.text, fontSize: 15),
                cursorColor: AppColors.primary,
                decoration: InputDecoration(
                  hintText: searchHint,
                  hintStyle: const TextStyle(color: AppColors.hint),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: AppColors.hint,
                  ),
                  filled: true,
                  fillColor: AppColors.field,
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(
                    vertical: context.sh(12),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(context.sw(12)),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
          ],
        ],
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
              width: context.sw(72),
              height: context.sw(72),
              decoration: const BoxDecoration(
                color: AppColors.primarySoft,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: context.sw(32), color: AppColors.primary),
            ),
            SizedBox(height: context.sh(16)),
            AppText(
              title,
              size: 17,
              weight: FontWeight.w600,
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
