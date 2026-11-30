import 'package:connectingapp/const/color_constant.dart';
import 'package:connectingapp/const/common_text_widget.dart';
import 'package:connectingapp/const/size_constant.dart';
import 'package:flutter/material.dart';

/// Purple rounded header used by the tab screens. Optional search field.
class TabHeader extends StatelessWidget {
  final String title;
  final ValueChanged<String>? onSearch;
  final Widget? trailing;
  const TabHeader({super.key, required this.title, this.onSearch, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        context.sw(16),
        MediaQuery.paddingOf(context).top + context.sh(12),
        context.sw(16),
        context.sh(16),
      ),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(context.sw(28)),
          bottomRight: Radius.circular(context.sw(28)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              AppText(
                title,
                size: 24,
                weight: FontWeight.bold,
                color: Colors.white,
              ),
              if (trailing != null) trailing!,
            ],
          ),
          if (onSearch != null) ...[
            SizedBox(height: context.sh(8)),
            TextField(
              onChanged: onSearch,
              style: const TextStyle(color: Colors.white),
              cursorColor: Colors.white,
              decoration: InputDecoration(
                hintText: 'Search',
                hintStyle: const TextStyle(color: Colors.white70),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: Colors.white70,
                ),
                filled: true,
                fillColor: Colors.white.withOpacity(0.2),
                contentPadding: EdgeInsets.symmetric(vertical: context.sh(12)),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(context.sw(14)),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
