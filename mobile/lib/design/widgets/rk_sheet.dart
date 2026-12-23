import 'package:flutter/material.dart';

import 'package:rider_khata/design/app_theme_builder.dart';

/// Opens a spring-styled modal bottom sheet matching Design System v2 radii.
Future<T?> showRkSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: context.rkColors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(context.rkRadii.lg),
      ),
    ),
    builder: builder,
  );
}

/// Tokenized bottom-sheet content wrapper handling keyboard inset safely.
class RkSheet extends StatelessWidget {
  final String? title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;

  const RkSheet({
    super.key,
    this.title,
    this.subtitle,
    this.trailing,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final s = context.rkSpacing;
    final t = context.rkType;
    final insetBottom = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(s.md, 0, s.md, insetBottom + s.md),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null || trailing != null) ...[
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (title != null) Text(title!, style: t.title),
                      if (subtitle != null) Text(subtitle!, style: t.caption),
                    ],
                  ),
                ),
                ?trailing,
              ],
            ),
            SizedBox(height: s.sm),
          ],
          Flexible(child: child),
        ],
      ),
    );
  }
}
