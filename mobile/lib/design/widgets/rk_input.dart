import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:rider_khata/design/app_icons.dart';
import 'package:rider_khata/design/app_theme_builder.dart';

/// Tokenized form input supporting hardware keyboard, clipboard paste, cursor
/// selection, live Violet focus ring, and icon+text error clarity.
class RkInput extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String label;
  final String? hint;
  final String? prefixText;
  final String? helperBadge;
  final Color? helperBadgeColor;
  final IconData? prefixIcon;
  final Widget? suffixIcon;
  final String? errorText;
  final TextInputType keyboardType;
  final TextInputAction textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final bool obscureText;
  final bool readOnly;
  final bool showCursor;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onTap;

  const RkInput({
    super.key,
    required this.controller,
    required this.label,
    this.focusNode,
    this.hint,
    this.prefixText,
    this.helperBadge,
    this.helperBadgeColor,
    this.prefixIcon,
    this.suffixIcon,
    this.errorText,
    this.keyboardType = TextInputType.text,
    this.textInputAction = TextInputAction.next,
    this.inputFormatters,
    this.obscureText = false,
    this.readOnly = false,
    this.showCursor = true,
    this.enabled = true,
    this.onChanged,
    this.onSubmitted,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final t = context.rkType;
    final r = context.rkRadii;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (helperBadge != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(label, style: t.caption),
                Text(
                  helperBadge!,
                  style: t.caption.copyWith(
                    color: helperBadgeColor ?? c.incomeInk,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        TextField(
          controller: controller,
          focusNode: focusNode,
          enabled: enabled,
          readOnly: readOnly,
          showCursor: showCursor,
          obscureText: obscureText,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          inputFormatters: inputFormatters,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          onTap: onTap,
          style: t.subtitle.copyWith(
            color: c.textPrimary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
          decoration: InputDecoration(
            labelText: helperBadge == null ? label : null,
            hintText: hint,
            prefixText: prefixText,
            prefixIcon: prefixIcon != null ? Icon(prefixIcon, size: 19) : null,
            suffixIcon: suffixIcon,
            filled: true,
            fillColor: c.surfaceRaised,
            enabledBorder: OutlineInputBorder(
              borderRadius: r.smRadius,
              borderSide: BorderSide(
                color: errorText != null ? c.destructive : c.outline,
                width: errorText != null ? 1.5 : 1.0,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: r.smRadius,
              borderSide: BorderSide(
                color: errorText != null ? c.destructive : c.violet,
                width: 2.0,
              ),
            ),
          ),
        ),
        if (errorText != null) ...[
          const SizedBox(height: 5),
          Row(
            children: [
              Icon(AppIcons.alert, size: 14, color: c.destructive),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  errorText!,
                  style: t.caption.copyWith(color: c.destructive),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
