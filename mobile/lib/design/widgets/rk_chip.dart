import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:rider_khata/design/app_theme_builder.dart';

/// Tokenized selection chip with Violet active highlight and category icon slot.
class RkChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;
  final Color? iconColor;

  const RkChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final t = context.rkType;
    final r = context.rkRadii;
    final m = context.rkMotion;
    final reduce = MediaQuery.disableAnimationsOf(context);

    final bg = selected ? c.badgeBackground(c.violet) : c.surfaceRaised;
    final border = selected ? c.violet : c.outline;
    final fg = selected ? c.violet : c.textPrimary;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onTap!();
                },
          borderRadius: r.smRadius,
          child: AnimatedContainer(
            duration: m.resolve(m.quick, reduceMotion: reduce),
            curve: m.enterCurve,
            constraints: const BoxConstraints(minHeight: 42),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: r.smRadius,
              border: Border.all(color: border, width: selected ? 1.5 : 1.0),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 15, color: iconColor ?? fg),
                  const SizedBox(width: 6),
                ],
                Text(label, style: t.label.copyWith(color: fg, fontSize: 12.5)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Option descriptor for [RkSegmentedBar].
class RkSegmentOption<T> {
  final T value;
  final String label;
  final IconData? icon;

  const RkSegmentOption({required this.value, required this.label, this.icon});
}

/// Pill segmented toggle bar supporting both Hero-gradient dark scrim and
/// standard surface styles without Material purple ripples.
class RkSegmentedBar<T> extends StatelessWidget {
  final List<RkSegmentOption<T>> options;
  final T selected;
  final ValueChanged<T> onChanged;
  final bool onHeroGradient;
  final bool expanded;

  const RkSegmentedBar({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.onHeroGradient = false,
    this.expanded = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final t = context.rkType;
    final r = context.rkRadii;
    final m = context.rkMotion;
    final reduce = MediaQuery.disableAnimationsOf(context);

    final trackBg = onHeroGradient ? c.heroScrim : c.surfaceRaised;
    final trackBorder = onHeroGradient ? Colors.transparent : c.outline;

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: trackBg,
        borderRadius: r.pillRadius,
        border: Border.all(color: trackBorder),
      ),
      child: Row(
        mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
        children: options.map((opt) {
          final isSelected = opt.value == selected;
          final pillBg = isSelected
              ? (onHeroGradient ? c.heroText : c.violetSolid)
              : Colors.transparent;
          final heroSelectedInk = c.brightness == Brightness.dark
              ? c.bg
              : c.textPrimary;
          final pillFg = isSelected
              ? (onHeroGradient ? heroSelectedInk : c.heroText)
              : (onHeroGradient ? c.heroText : c.textMuted);

          final child = Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                if (opt.value != selected) {
                  HapticFeedback.selectionClick();
                  onChanged(opt.value);
                }
              },
              borderRadius: r.pillRadius,
              child: AnimatedContainer(
                duration: m.resolve(m.quick, reduceMotion: reduce),
                curve: m.enterCurve,
                constraints: const BoxConstraints(minHeight: 34),
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: pillBg,
                  borderRadius: r.pillRadius,
                ),
                alignment: Alignment.center,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (opt.icon != null) ...[
                      Icon(opt.icon, size: 14, color: pillFg),
                      const SizedBox(width: 5),
                    ],
                    Flexible(
                      child: Text(
                        opt.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.label.copyWith(fontSize: 12, color: pillFg),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );

          return expanded ? Expanded(child: child) : child;
        }).toList(),
      ),
    );
  }
}
