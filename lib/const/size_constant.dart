import 'package:flutter/material.dart';

extension Responsive on BuildContext {
  double sw(double v) => v * MediaQuery.sizeOf(this).width / 375;
  double sh(double v) => v * MediaQuery.sizeOf(this).height / 812;
}
