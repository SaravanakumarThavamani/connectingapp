import 'package:connectingapp/const/color_constant.dart';
import 'package:connectingapp/const/common_text_widget.dart';
import 'package:connectingapp/const/size_constant.dart';
import 'package:flutter/material.dart';

/// Shared layout for login and sign up: gradient header with the brand, then
/// a floating white card that holds the form.
class AuthScaffold extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool showBack;
  final List<Widget> children;
  final Widget footer;

  const AuthScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    required this.footer,
    this.showBack = false,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          children: [
            _Header(title: title, subtitle: subtitle, showBack: showBack),
            Transform.translate(
              offset: Offset(0, -context.sh(26)),
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    margin: EdgeInsets.symmetric(horizontal: context.sw(20)),
                    padding: EdgeInsets.all(context.sw(20)),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(context.sw(24)),
                      boxShadow: AppShadows.card,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: children,
                    ),
                  ),
                  SizedBox(height: context.sh(8)),
                  footer,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool showBack;
  const _Header({
    required this.title,
    required this.subtitle,
    required this.showBack,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        context.sw(showBack ? 8 : 24),
        MediaQuery.paddingOf(context).top + context.sh(showBack ? 6 : 28),
        context.sw(24),
        context.sh(56),
      ),
      decoration: const BoxDecoration(
        gradient: AppColors.gradient,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(36),
          bottomRight: Radius.circular(36),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (showBack)
                IconButton(
                  onPressed: () => Navigator.maybePop(context),
                  icon: const Icon(
                    Icons.arrow_back_rounded,
                    color: Colors.white,
                  ),
                ),
              Container(
                width: context.sw(40),
                height: context.sw(40),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(context.sw(12)),
                ),
                child: Icon(
                  Icons.forum_rounded,
                  size: context.sw(22),
                  color: Colors.white,
                ),
              ),
              SizedBox(width: context.sw(10)),
              const AppText(
                'ChatCall',
                size: 18,
                weight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: -0.3,
              ),
            ],
          ),
          SizedBox(height: context.sh(28)),
          Padding(
            padding: EdgeInsets.only(left: context.sw(showBack ? 16 : 0)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  title,
                  size: 30,
                  weight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: -0.8,
                ),
                SizedBox(height: context.sh(8)),
                AppText(
                  subtitle,
                  size: 15,
                  color: Colors.white70,
                  height: 1.4,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
