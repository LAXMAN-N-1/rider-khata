import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:rider_khata/design/app_icons.dart';
import 'package:rider_khata/design/app_theme_builder.dart';

/// Editing operations for [RkKeypad] interacting with any active
/// [TextEditingController] while preserving cursor position and selection.
class RkKeypadControllerHelper {
  RkKeypadControllerHelper._();

  /// Inserts [token] at the active cursor/selection in [controller],
  /// enforcing character filtering ([allowPlus], [allowDecimal]) and capping
  /// total length. Keeps hardware keyboard, paste, and tap editing consistent.
  static void insertText(
    TextEditingController controller,
    String token, {
    bool allowPlus = true,
    bool allowDecimal = true,
    int maxLength = 18,
  }) {
    if (token == '+' && !allowPlus) return;
    if (token == '.' && !allowDecimal) return;

    final value = controller.value;
    final text = value.text;
    var start = value.selection.start;
    var end = value.selection.end;
    if (start < 0 || end < 0 || start > text.length || end > text.length) {
      start = text.length;
      end = text.length;
    }

    // Prevent consecutive '+' or '.' inside a single term.
    if (token == '+') {
      if (start == 0) return;
      if (start > 0 && text[start - 1] == '+') return;
    }
    if (token == '.') {
      final before = text.substring(0, start);
      final currentTerm = before.split('+').last;
      if (currentTerm.contains('.')) return;
    }

    final next = text.replaceRange(start, end, token);
    if (next.length > maxLength) return;

    final caret = start + token.length;
    controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: caret),
      composing: TextRange.empty,
    );
  }

  /// Deletes the selected range or the single character immediately before
  /// the cursor in [controller].
  static void backspace(TextEditingController controller) {
    final value = controller.value;
    final text = value.text;
    if (text.isEmpty) return;

    var start = value.selection.start;
    var end = value.selection.end;
    if (start < 0 || end < 0 || start > text.length || end > text.length) {
      start = text.length;
      end = text.length;
    }

    if (start != end) {
      final next = text.replaceRange(start, end, '');
      controller.value = TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(offset: start),
        composing: TextRange.empty,
      );
      return;
    }

    if (start == 0) return;
    final next = text.replaceRange(start - 1, start, '');
    controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: start - 1),
      composing: TextRange.empty,
    );
  }
}

/// Tactile rider-friendly numeric keypad supporting `+` km sum expressions,
/// cursor-aware insertion, TalkBack labels, 48dp minimum key targets, and
/// explicit [Next] / [Done] / [Save] actions.
class RkKeypad extends StatelessWidget {
  final TextEditingController? activeController;
  final bool allowPlus;
  final bool allowDecimal;
  final bool hapticEnabled;
  final bool canSave;
  final VoidCallback? onNext;
  final VoidCallback? onDone;
  final VoidCallback? onSave;

  const RkKeypad({
    super.key,
    required this.activeController,
    this.allowPlus = true,
    this.allowDecimal = true,
    this.hapticEnabled = true,
    this.canSave = true,
    this.onNext,
    this.onDone,
    this.onSave,
  });

  void _tap(VoidCallback? fn) {
    if (fn == null) return;
    if (hapticEnabled) HapticFeedback.selectionClick();
    fn();
  }

  void _digit(String ch) {
    final ctrl = activeController;
    if (ctrl == null) return;
    if (hapticEnabled) HapticFeedback.selectionClick();
    RkKeypadControllerHelper.insertText(
      ctrl,
      ch,
      allowPlus: allowPlus,
      allowDecimal: allowDecimal,
    );
  }

  void _backspace() {
    final ctrl = activeController;
    if (ctrl == null) return;
    if (hapticEnabled) HapticFeedback.lightImpact();
    RkKeypadControllerHelper.backspace(ctrl);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final t = context.rkType;
    final r = context.rkRadii;

    Widget cell({
      required String semanticLabel,
      required VoidCallback? onTap,
      String? label,
      IconData? icon,
      Color? bg,
      Color? fg,
      Color? borderColor,
    }) {
      final resolvedBg = bg ?? c.surfaceRaised;
      final resolvedFg = onTap == null ? c.textMuted : (fg ?? c.textPrimary);
      final resolvedBorder = borderColor ?? c.outline;

      return Semantics(
        button: true,
        enabled: onTap != null,
        label: semanticLabel,
        child: Material(
          color: resolvedBg,
          shape: RoundedRectangleBorder(
            borderRadius: r.smRadius,
            side: BorderSide(color: resolvedBorder),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: r.smRadius,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: icon != null
                      ? Icon(icon, size: 19, color: resolvedFg)
                      : FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            label ?? '',
                            style: t.subtitle.copyWith(
                              color: resolvedFg,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: cell(
                label: '1',
                semanticLabel: '1',
                onTap: () => _digit('1'),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: cell(
                label: '2',
                semanticLabel: '2',
                onTap: () => _digit('2'),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: cell(
                label: '3',
                semanticLabel: '3',
                onTap: () => _digit('3'),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: cell(
                label: '+',
                semanticLabel: 'Add plus for km sum',
                onTap: allowPlus ? () => _digit('+') : null,
                bg: allowPlus ? c.badgeBackground(c.violet) : c.surfaceRaised,
                fg: allowPlus ? c.violet : c.textMuted,
                borderColor: allowPlus ? c.violet : c.outline,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: cell(
                label: '4',
                semanticLabel: '4',
                onTap: () => _digit('4'),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: cell(
                label: '5',
                semanticLabel: '5',
                onTap: () => _digit('5'),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: cell(
                label: '6',
                semanticLabel: '6',
                onTap: () => _digit('6'),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: cell(
                icon: AppIcons.backspace,
                semanticLabel: 'Backspace',
                onTap: _backspace,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: cell(
                label: '7',
                semanticLabel: '7',
                onTap: () => _digit('7'),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: cell(
                label: '8',
                semanticLabel: '8',
                onTap: () => _digit('8'),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: cell(
                label: '9',
                semanticLabel: '9',
                onTap: () => _digit('9'),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: cell(
                label: 'Next',
                semanticLabel: 'Move to next field',
                onTap: onNext == null ? null : () => _tap(onNext),
                fg: onNext == null ? c.textMuted : c.violet,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: cell(
                label: '.',
                semanticLabel: 'Decimal point',
                onTap: allowDecimal ? () => _digit('.') : null,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: cell(
                label: '0',
                semanticLabel: '0',
                onTap: () => _digit('0'),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: cell(
                label: 'Done',
                semanticLabel: 'Done editing',
                onTap: onDone == null ? null : () => _tap(onDone),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: cell(
                label: 'Save',
                semanticLabel: 'Save entry',
                onTap: canSave && onSave != null ? () => _tap(onSave) : null,
                bg: canSave && onSave != null ? c.flame : c.surfaceRaised,
                fg: canSave && onSave != null ? c.heroText : c.textMuted,
                borderColor: canSave && onSave != null ? c.flame : c.outline,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
