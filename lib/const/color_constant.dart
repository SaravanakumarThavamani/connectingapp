import 'package:flutter/material.dart';

/// Design tokens. One calm teal for brand and actions, one green reserved for
/// "live" states (online, accept call), red only for destructive/missed.
class AppColors {
  // Brand
  static const primary = Color(0xFF0F6B7A);
  static const primaryDark = Color(0xFF0A3F4A); // call screens
  static const primarySoft = Color(0xFFE3F0F2); // tinted fills, selected states

  // Semantic
  static const accent = Color(0xFF1FA971); // online / accept
  static const danger = Color(0xFFD64545); // decline / missed / destructive
  static const warning = Color(0xFFE59A1F);

  // Surfaces
  static const bg = Color(0xFFF4F6F8);
  static const surface = Colors.white;
  static const outline = Color(0xFFE3E8EE);
  static const field = Color(0xFFEBEFF3); // search + input fills

  // Text
  static const text = Color(0xFF0F1B2D);
  static const textSecondary = Color(0xFF586577);
  static const hint = Color(0xFF8792A2);

  // Brand gradient used on headers and primary buttons
  static const gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primaryDark, primary],
  );
}

class AppShadows {
  static const card = <BoxShadow>[
    BoxShadow(color: Color(0x140F1B2D), blurRadius: 20, offset: Offset(0, 8)),
  ];
  static const soft = <BoxShadow>[
    BoxShadow(color: Color(0x0D0F1B2D), blurRadius: 10, offset: Offset(0, 3)),
  ];
}
