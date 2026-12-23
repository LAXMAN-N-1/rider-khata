import 'package:flutter/material.dart';

import 'package:rider_khata/design/app_icons.dart';
import 'package:rider_khata/design/app_theme_builder.dart';
import 'package:rider_khata/design/widgets/rk_button.dart';
import 'package:rider_khata/design/widgets/rk_card.dart';

/// Left-aligned illustrated empty or error state card with one clear CTA.
class RkEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool isError;

  const RkEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.isError = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final t = context.rkType;
    final s = context.rkSpacing;
    final accent = isError ? c.destructive : c.aquaInk;

    return RkCard(
      borderColor: isError ? c.destructive : c.outline,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: c.badgeBackground(accent),
                  borderRadius: context.rkRadii.smRadius,
                ),
                alignment: Alignment.center,
                child: Icon(
                  isError ? AppIcons.alert : icon,
                  size: 20,
                  color: accent,
                ),
              ),
              SizedBox(width: s.sm),
              Expanded(
                child: Text(
                  title,
                  style: t.subtitle.copyWith(
                    color: isError ? c.destructive : c.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: s.xs),
          Text(message, style: t.body.copyWith(color: c.textMuted)),
          if (actionLabel != null && onAction != null) ...[
            SizedBox(height: s.md),
            RkButton(
              label: actionLabel!,
              onPressed: onAction,
              variant: isError
                  ? RkButtonVariant.outline
                  : RkButtonVariant.primary,
              compact: true,
            ),
          ],
        ],
      ),
    );
  }
}
