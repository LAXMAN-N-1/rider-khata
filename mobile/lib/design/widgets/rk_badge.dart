import 'package:flutter/material.dart';

import 'package:rider_khata/design/app_theme_builder.dart';

/// Semantic tones for [RkBadge].
enum RkBadgeTone { income, violet, aqua, warning, gold, flame, danger, neutral }

/// Tokenized rounded status badge pairing crisp icon + AA-safe label text.
class RkBadge extends StatelessWidget {
  final String label;
  final RkBadgeTone tone;
  final IconData? icon;

  const RkBadge({
    super.key,
    required this.label,
    this.tone = RkBadgeTone.neutral,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final t = context.rkType;
    final r = context.rkRadii;

    Color fg;
    switch (tone) {
      case RkBadgeTone.income:
        fg = c.incomeInk;
      case RkBadgeTone.violet:
        fg = c.violet;
      case RkBadgeTone.aqua:
        fg = c.aquaInk;
      case RkBadgeTone.warning:
        fg = c.warningInk;
      case RkBadgeTone.gold:
        fg = c.goldInk;
      case RkBadgeTone.flame:
        fg = c.flameInk;
      case RkBadgeTone.danger:
        fg = c.destructive;
      case RkBadgeTone.neutral:
        fg = c.textMuted;
    }

    final bg = tone == RkBadgeTone.neutral
        ? c.surfaceRaised
        : c.badgeBackground(fg);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: r.pillRadius),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.caption.copyWith(color: fg, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
