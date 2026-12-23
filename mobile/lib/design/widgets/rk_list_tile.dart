import 'package:flutter/material.dart';

import 'package:rider_khata/design/app_icons.dart';
import 'package:rider_khata/design/app_theme_builder.dart';
import 'package:rider_khata/design/widgets/rk_card.dart';

/// Rider ledger row with unified icon badge, semantic signed amount, and
/// optional swipe-to-edit / swipe-to-delete actions.
class RkListTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final String amountText;
  final String? secondaryRightText;
  final Color? amountColor;
  final IconData icon;
  final Color? iconColor;
  final Widget? badge;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const RkListTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.amountText,
    this.secondaryRightText,
    this.amountColor,
    required this.icon,
    this.iconColor,
    this.badge,
    this.onTap,
    this.onEdit,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final t = context.rkType;
    final r = context.rkRadii;
    final effectiveIconColor = iconColor ?? c.violet;

    final card = RkCard(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      onTap: onTap ?? onEdit,
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: c.badgeBackground(effectiveIconColor),
              borderRadius: r.smRadius,
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 18, color: effectiveIconColor),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.body.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (badge != null) ...[const SizedBox(width: 6), badge!],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: t.caption,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                amountText,
                style: t.tabularMetric.copyWith(
                  color: amountColor ?? c.textPrimary,
                ),
              ),
              if (secondaryRightText != null)
                Text(secondaryRightText!, style: t.caption),
            ],
          ),
        ],
      ),
    );

    if (onDelete == null && onEdit == null) return card;

    return Dismissible(
      key: ValueKey('rk_tile_${title}_${subtitle}_$amountText'),
      direction: onDelete != null && onEdit != null
          ? DismissDirection.horizontal
          : (onDelete != null
                ? DismissDirection.endToStart
                : DismissDirection.startToEnd),
      confirmDismiss: (dir) async {
        if (dir == DismissDirection.startToEnd && onEdit != null) {
          onEdit!();
          return false;
        }
        return dir == DismissDirection.endToStart && onDelete != null;
      },
      onDismissed: (dir) {
        if (dir == DismissDirection.endToStart) {
          onDelete?.call();
        }
      },
      background: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: c.badgeBackground(c.violet),
          borderRadius: r.mdRadius,
        ),
        child: Icon(AppIcons.edit, color: c.violet, size: 20),
      ),
      secondaryBackground: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: c.badgeBackground(c.destructive),
          borderRadius: r.mdRadius,
        ),
        child: Icon(AppIcons.delete, color: c.destructive, size: 20),
      ),
      child: card,
    );
  }
}
