import 'package:connectingapp/const/color_constant.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// Responsive helpers (375x812 baseline) - no GetX needed, works with MaterialApp.
double _sw(BuildContext c, double v) => v * MediaQuery.sizeOf(c).width / 375;
double _sh(BuildContext c, double v) => v * MediaQuery.sizeOf(c).height / 812;
double _sp(BuildContext c, double v) => v * MediaQuery.sizeOf(c).width / 375;

/// Common Text widget. Every parameter is optional.
class AppText extends StatelessWidget {
  final String? text;
  final double? size;
  final FontWeight? weight;
  final Color? color;
  final TextAlign? align;
  final int? maxLines;
  final TextOverflow? overflow;
  final double? height;
  final double? letterSpacing;
  final FontStyle? fontStyle;
  final TextDecoration? decoration;
  final String? fontFamily;
  final TextStyle? style; // merged on top of the values above
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;

  const AppText(
    this.text, {
    super.key,
    this.size,
    this.weight,
    this.color,
    this.align,
    this.maxLines,
    this.overflow,
    this.height,
    this.letterSpacing,
    this.fontStyle,
    this.decoration,
    this.fontFamily,
    this.style,
    this.padding,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final base = DefaultTextStyle.of(context).style;
    Widget w = Text(
      text ?? '',
      textAlign: align,
      maxLines: maxLines,
      overflow: overflow ?? (maxLines != null ? TextOverflow.ellipsis : null),
      style: base
          .copyWith(
            fontSize: size != null ? _sp(context, size!) : null,
            fontWeight: weight,
            color: color,
            height: height,
            letterSpacing: letterSpacing,
            fontStyle: fontStyle,
            decoration: decoration,
            fontFamily: fontFamily,
          )
          .merge(style),
    );
    if (padding != null) w = Padding(padding: padding!, child: w);
    if (onTap != null) w = GestureDetector(onTap: onTap, child: w);
    return w;
  }
}

/// Common TextFormField. Every parameter is optional.
class AppTextFormField extends StatelessWidget {
  final TextEditingController? controller;
  final String? label;
  final String? hint;
  final String? initialValue;
  final String? errorText;
  final String? helperText;
  final String? counterText;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final IconData? prefixIconData;
  final IconData? suffixIconData;
  final VoidCallback? onSuffixTap;
  final bool obscureText;
  final bool readOnly;
  final bool enabled;
  final bool autofocus;
  final bool filled;
  final Color? fillColor;
  final Color? borderColor;
  final Color? focusedBorderColor;
  final Color? textColor;
  final Color? hintColor;
  final double? borderRadius;
  final double? fontSize;
  final int? maxLines;
  final int? minLines;
  final int? maxLength;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;
  final EdgeInsetsGeometry? contentPadding;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onTap;
  final FocusNode? focusNode;
  final AutovalidateMode? autovalidateMode;

  const AppTextFormField({
    super.key,
    this.controller,
    this.label,
    this.hint,
    this.initialValue,
    this.errorText,
    this.helperText,
    this.counterText,
    this.prefixIcon,
    this.suffixIcon,
    this.prefixIconData,
    this.suffixIconData,
    this.onSuffixTap,
    this.obscureText = false,
    this.readOnly = false,
    this.enabled = true,
    this.autofocus = false,
    this.filled = true,
    this.fillColor,
    this.borderColor,
    this.focusedBorderColor,
    this.textColor,
    this.hintColor,
    this.borderRadius,
    this.fontSize,
    this.maxLines,
    this.minLines,
    this.maxLength,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
    this.contentPadding,
    this.validator,
    this.onChanged,
    this.onSubmitted,
    this.onTap,
    this.focusNode,
    this.autovalidateMode,
  });

  OutlineInputBorder _border(BuildContext c, Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(_sw(c, borderRadius ?? 14)),
    borderSide: BorderSide(
      color: color,
      width: color == AppColors.primary ? 1.6 : 1,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final base = borderColor ?? AppColors.outline;
    final focus = focusedBorderColor ?? Theme.of(context).colorScheme.primary;

    Widget? suffix = suffixIcon;
    if (suffix == null && suffixIconData != null) {
      suffix = IconButton(
        icon: Icon(suffixIconData, size: _sw(context, 20)),
        onPressed: onSuffixTap,
      );
    }

    return TextFormField(
      controller: controller,
      initialValue: controller == null ? initialValue : null,
      focusNode: focusNode,
      obscureText: obscureText,
      readOnly: readOnly,
      enabled: enabled,

      autofocus: autofocus,
      maxLines: obscureText ? 1 : (maxLines ?? 1),
      minLines: minLines,
      maxLength: maxLength,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      textCapitalization: textCapitalization,
      inputFormatters: inputFormatters,
      validator: validator,
      autovalidateMode: autovalidateMode,
      onChanged: onChanged,
      onFieldSubmitted: onSubmitted,
      onTap: onTap,
      style: TextStyle(
        fontSize: _sp(context, fontSize ?? 14),
        color: textColor,
      ),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        errorText: errorText,
        helperText: helperText,
        counterText: '',
        hintStyle: TextStyle(
          fontSize: _sp(context, fontSize ?? 14),
          color: hintColor,
        ),
        filled: filled,
        fillColor: fillColor ?? AppColors.surface,
        isDense: true,
        contentPadding:
            contentPadding ??
            EdgeInsets.symmetric(
              horizontal: _sw(context, 14),
              vertical: _sh(context, 14),
            ),
        prefixIcon:
            prefixIcon ??
            (prefixIconData != null
                ? Icon(prefixIconData, size: _sw(context, 20))
                : null),
        suffixIcon: suffix,
        border: _border(context, base),
        enabledBorder: _border(context, base),
        disabledBorder: _border(context, base),
        focusedBorder: _border(context, focus),
        errorBorder: _border(context, AppColors.danger),
        focusedErrorBorder: _border(context, AppColors.danger),
      ),
    );
  }
}
