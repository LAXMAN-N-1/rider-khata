import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:rider_khata/design/app_icons.dart';
import 'package:rider_khata/design/app_theme_builder.dart';

/// Semantic button variants enforcing Flame primary CTAs, Violet calm actions,
/// Outlined neutral actions, and Crimson outlined destructive actions.
enum RkButtonVariant { primary, calm, outline, destructive, ghost }

/// Tokenized Rider Khata button with 48dp minimum target height, optional haptic
/// feedback, and loading/success animated state switcher.
class RkButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final RkButtonVariant variant;
  final IconData? icon;
  final bool loading;
  final bool succeeded;
  final bool fullWidth;
  final bool compact;
  final bool hapticEnabled;

  const RkButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = RkButtonVariant.primary,
    this.icon,
    this.loading = false,
    this.succeeded = false,
    this.fullWidth = true,
    this.compact = false,
    this.hapticEnabled = true,
  });

  void _handleTap() {
    if (hapticEnabled) {
      HapticFeedback.selectionClick();
    }
    onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final t = context.rkType;
    final r = context.rkRadii;
    final m = context.rkMotion;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final enabled = onPressed != null && !loading && !succeeded;

    Color bg;
    Color fg;
    BorderSide? border;
    switch (variant) {
      case RkButtonVariant.primary:
        bg = enabled ? c.flame : c.surfaceRaised;
        fg = enabled ? c.heroText : c.textMuted;
      case RkButtonVariant.calm:
        bg = enabled ? c.violetSolid : c.surfaceRaised;
        fg = enabled ? c.heroText : c.textMuted;
      case RkButtonVariant.outline:
        bg = c.surfaceRaised;
        fg = enabled ? c.textPrimary : c.textMuted;
        border = BorderSide(color: c.outline);
      case RkButtonVariant.destructive:
        bg = Colors.transparent;
        fg = enabled ? c.destructive : c.textMuted;
        border = BorderSide(
          color: enabled ? c.destructive : c.outline,
          width: 1.5,
        );
      case RkButtonVariant.ghost:
        bg = Colors.transparent;
        fg = enabled ? c.violet : c.textMuted;
    }

    final content = AnimatedSwitcher(
      duration: m.resolve(m.quick, reduceMotion: reduce),
      child: succeeded
          ? Icon(
              AppIcons.check,
              key: const ValueKey('rk_btn_done'),
              size: 20,
              color: fg,
            )
          : loading
          ? SizedBox(
              key: const ValueKey('rk_btn_load'),
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2.2, color: fg),
            )
          : Row(
              key: ValueKey('rk_btn_$label'),
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 17, color: fg),
                  const SizedBox(width: 7),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.label.copyWith(
                      color: fg,
                      fontSize: compact ? 12.5 : 14,
                    ),
                  ),
                ),
              ],
            ),
    );

    final minHeight = compact ? 42.0 : 48.0;
    final minSize = Size(fullWidth ? double.infinity : 48, minHeight);
    final pad = EdgeInsets.symmetric(
      horizontal: compact ? 12 : 16,
      vertical: 10,
    );

    if (variant == RkButtonVariant.primary || variant == RkButtonVariant.calm) {
      return Semantics(
        button: true,
        enabled: enabled,
        label: label,
        child: FilledButton(
          onPressed: enabled ? _handleTap : null,
          style: ButtonStyle(
            minimumSize: WidgetStateProperty.all(minSize),
            padding: WidgetStateProperty.all(pad),
            backgroundColor: WidgetStateProperty.all(bg),
            foregroundColor: WidgetStateProperty.all(fg),
            shape: WidgetStateProperty.all(
              RoundedRectangleBorder(borderRadius: r.smRadius),
            ),
          ),
          child: content,
        ),
      );
    }

    if (variant == RkButtonVariant.outline ||
        variant == RkButtonVariant.destructive) {
      return Semantics(
        button: true,
        enabled: enabled,
        label: label,
        child: OutlinedButton(
          onPressed: enabled ? _handleTap : null,
          style: ButtonStyle(
            minimumSize: WidgetStateProperty.all(minSize),
            padding: WidgetStateProperty.all(pad),
            backgroundColor: WidgetStateProperty.all(bg),
            foregroundColor: WidgetStateProperty.all(fg),
            side: WidgetStateProperty.all(border),
            shape: WidgetStateProperty.all(
              RoundedRectangleBorder(borderRadius: r.smRadius),
            ),
          ),
          child: content,
        ),
      );
    }

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: TextButton(
        onPressed: enabled ? _handleTap : null,
        style: ButtonStyle(
          minimumSize: WidgetStateProperty.all(minSize),
          padding: WidgetStateProperty.all(pad),
          foregroundColor: WidgetStateProperty.all(fg),
        ),
        child: content,
      ),
    );
  }
}
