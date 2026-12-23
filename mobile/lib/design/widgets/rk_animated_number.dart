import 'package:flutter/material.dart';

import 'package:rider_khata/design/app_theme_builder.dart';

/// Smoothly counts integer values (e.g. paise -> formatted INR) when updated,
/// respecting Reduce Motion and Minimal animation tiers.
class RkAnimatedNumber extends StatelessWidget {
  final int value;
  final String Function(int value) formatter;
  final TextStyle? style;

  const RkAnimatedNumber({
    super.key,
    required this.value,
    required this.formatter,
    this.style,
  });

  @override
  Widget build(BuildContext context) {
    final m = context.rkMotion;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final duration = m.resolve(m.emphasized, reduceMotion: reduce);
    final effectiveStyle = (style ?? context.rkType.tabularHero).copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    if (duration == Duration.zero) {
      return Text(formatter(value), style: effectiveStyle);
    }

    return TweenAnimationBuilder<int>(
      tween: IntTween(begin: value, end: value),
      duration: duration,
      curve: m.enterCurve,
      builder: (context, animatedValue, _) {
        return Text(formatter(animatedValue), style: effectiveStyle);
      },
    );
  }
}
