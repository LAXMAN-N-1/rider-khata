import 'package:flutter/material.dart';

import 'package:rider_khata/design/app_theme_builder.dart';

/// Calm tonal surface card adhering strictly to Design System v2 elevation
/// (soft dual shadows in Light mode; hairline outline + tonal step in Dark).
class RkCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final bool raised;
  final Color? borderColor;
  final VoidCallback? onTap;

  const RkCard({
    super.key,
    required this.child,
    this.padding,
    this.raised = false,
    this.borderColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final r = context.rkRadii;
    final s = context.rkSpacing;
    final sh = context.rkShadows;
    final bg = raised ? c.surfaceRaised : c.surface;
    final side = BorderSide(color: borderColor ?? c.outline, width: 1);

    final box = DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: r.mdRadius,
        border: Border.fromBorderSide(side),
        boxShadow: raised ? const [] : sh.card,
      ),
      child: onTap == null
          ? Padding(padding: padding ?? EdgeInsets.all(s.md), child: child)
          : Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onTap,
                borderRadius: r.mdRadius,
                child: Padding(
                  padding: padding ?? EdgeInsets.all(s.md),
                  child: child,
                ),
              ),
            ),
    );
    return box;
  }
}

/// Flame-to-Violet gradient surface reserved strictly for hero money cards,
/// launch scenes, and celebration moments.
class HeroGradientCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;

  const HeroGradientCard({super.key, required this.child, this.padding});

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final r = context.rkRadii;
    final s = context.rkSpacing;
    final sh = context.rkShadows;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r.lgRadius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c.heroStart, c.heroEnd],
        ),
        boxShadow: sh.hero,
      ),
      child: Padding(
        padding: padding ?? EdgeInsets.all(s.md),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: c.heroText),
          child: child,
        ),
      ),
    );
  }
}
