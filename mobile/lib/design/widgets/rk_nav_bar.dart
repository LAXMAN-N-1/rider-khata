import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:rider_khata/design/app_theme_builder.dart';

/// Destination descriptor for [RkNavBar].
class RkNavDestination {
  final IconData icon;
  final String label;

  const RkNavDestination({required this.icon, required this.label});
}

/// Custom animated 5-tab navigation bar with a Violet morphing pill indicator
/// and crisp Lucide stroke icons (zero Material purple ripple).
class RkNavBar extends StatelessWidget {
  final int currentIndex;
  final List<RkNavDestination> destinations;
  final ValueChanged<int> onTap;

  const RkNavBar({
    super.key,
    required this.currentIndex,
    required this.destinations,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final t = context.rkType;
    final r = context.rkRadii;
    final m = context.rkMotion;
    final reduce = MediaQuery.disableAnimationsOf(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.outline)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 66,
          child: Row(
            children: List.generate(destinations.length, (i) {
              final dest = destinations[i];
              final selected = i == currentIndex;
              final color = selected ? c.violet : c.textMuted;

              return Expanded(
                child: Semantics(
                  button: true,
                  selected: selected,
                  label: dest.label,
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onTap(i);
                    },
                    splashColor: Colors.transparent,
                    highlightColor: Colors.transparent,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedContainer(
                          duration: m.resolve(m.quick, reduceMotion: reduce),
                          curve: m.enterCurve,
                          padding: EdgeInsets.symmetric(
                            horizontal: selected ? 14 : 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? c.badgeBackground(c.violet)
                                : Colors.transparent,
                            borderRadius: r.pillRadius,
                          ),
                          child: AnimatedScale(
                            scale: selected && !reduce ? 1.08 : 1.0,
                            duration: m.resolve(m.quick, reduceMotion: reduce),
                            curve: m.springCurve,
                            child: Icon(dest.icon, size: 20, color: color),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          dest.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.caption.copyWith(
                            fontSize: 11,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w600,
                            color: color,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
